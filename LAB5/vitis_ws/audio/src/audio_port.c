/* audio_port.c - the audio port of the Lab 5 system: USB Audio Class 2 device
 * (speaker + microphone, 16 bit stereo) on USB0 of the PS, with the FIFOs and the
 * registers of the Audio core of the DE1-SoC Computer (see audio_port.h).
 *
 * USB part: based on the xusbps_audio_example of the usbps driver (Xilinx/AMD,
 * MIT license): device set-up, interrupts, isochronous endpoints 1 OUT / 1 IN.
 *   EP1 OUT (PC -> board): every 1 ms a packet of SAMPLE_RATE/1000 frames;
 *                          the frames go into the read FIFOs (overflow = lost)
 *   EP1 IN  (board -> PC): every 1 ms a packet is taken from the write FIFOs;
 *                          when they are empty, silence is sent
 */
#include <string.h>
#include "xparameters.h"
#include "xusbps_ch9_audio.h"
#include "xusbps_class_audio.h"
#include "xil_cache.h"
#include "xinterrupt_wrap.h"
#include "audio_port.h"

/* ------------------------------------------------------------------ FIFOs */
/* one FIFO = ring of AUDIO_FIFO_DEPTH samples; head is written by the producer only,
 * tail by the consumer only (main program <-> USB interrupt) */
typedef struct {
	volatile int          data[AUDIO_FIFO_DEPTH];
	volatile unsigned int head, tail;
} fifo_t;

static fifo_t in_left, in_right;        /* read FIFOs  (from the PC) */
static fifo_t out_left, out_right;      /* write FIFOs (to the PC)   */

static unsigned int fifo_count(fifo_t *f) { return f->head - f->tail; }
static unsigned int fifo_space(fifo_t *f) { return AUDIO_FIFO_DEPTH - fifo_count(f); }

static void fifo_put(fifo_t *f, int v)
{
	if (fifo_space(f)) {
		f->data[f->head % AUDIO_FIFO_DEPTH] = v;
		f->head++;
	}
}

static int fifo_get(fifo_t *f)
{
	int v = 0;
	if (fifo_count(f)) {
		v = f->data[f->tail % AUDIO_FIFO_DEPTH];
		f->tail++;
	}
	return v;
}

void audio_control(int value)
{
	if (value & AUDIO_CR) {
		in_left.tail = in_left.head;
		in_right.tail = in_right.head;
	}
	if (value & AUDIO_CW) {
		out_left.head = out_left.tail;
		out_right.head = out_right.tail;
	}
}

static unsigned int field(unsigned int n) { return n > 255 ? 255 : n; }   /* 8-bit field */

unsigned int audio_fifospace(void)
{
	return (field(fifo_space(&out_left)) << 24) | (field(fifo_space(&out_right)) << 16) |
	       (field(fifo_count(&in_left)) << 8)   |  field(fifo_count(&in_right));
}

int  audio_read_left(void)        { return fifo_get(&in_left); }
int  audio_read_right(void)       { return fifo_get(&in_right); }
void audio_write_left(int s)      { fifo_put(&out_left, s); }
void audio_write_right(int s)     { fifo_put(&out_right, s); }

/* ------------------------------------------------------------------ USB */
#define FRAME_BYTES   (AUDIO_CHANNEL_NUM * AUDIO_FRAME_SIZE)        /* 4: L16 + R16 */
#define PACKET_FRAMES (SAMPLE_RATE / 1000)                          /* 1 ms packets */
#define PACKET_BYTES  (PACKET_FRAMES * FRAME_BYTES)

#define MEMORY_SIZE   (64 * 1024)
static u8 Buffer[MEMORY_SIZE] ALIGNMENT_CACHELINE;   /* endpoint descriptors (DMA) */

/* names used by xusbps_ch9_audio.c (set-interface handling) */
u8  BufferPtrTemp[1024] ALIGNMENT_CACHELINE;          /* EP1 OUT receive buffer */
s32 Index, Residue;
u8  FirstPktFrame = 1;
u8  *WrRamDiskPtr = BufferPtrTemp;
u8  AudioFreq[MAX_AUDIO_FREQ + 1][3];

#define TX_BUFS 4
static u8 TxBuf[TX_BUFS][256] ALIGNMENT_CACHELINE;   /* EP1 IN packets */
static int TxNext;

static struct Usb_DevData UsbInstance;
static XUsbPs PrivateData;

static void IsoOutHandler(void *CallBackRef, u32 RequestedBytes, u32 BytesTxed)
{
	struct Usb_DevData *InstancePtr = CallBackRef;
	s16 *p = (s16 *)BufferPtrTemp;
	u32 i;
	(void)RequestedBytes;

	/* the driver has already copied the packet here (memcpy through the cache) */
	for (i = 0; i < BytesTxed / FRAME_BYTES; i++) {
		fifo_put(&in_left,  p[2 * i]);
		fifo_put(&in_right, p[2 * i + 1]);
	}
	XUsbPs_EpDataBufferReceive((XUsbPs *)InstancePtr->PrivateData, ISO_EP,
				   BufferPtrTemp, PACKET_BYTES);
}

static void IsoInHandler(void *CallBackRef, u32 RequestedBytes, u32 BytesTxed)
{
	struct Usb_DevData *InstancePtr = CallBackRef;
	s16 *p = (s16 *)TxBuf[TxNext];
	int i;
	(void)RequestedBytes;
	(void)BytesTxed;

	for (i = 0; i < PACKET_FRAMES; i++) {
		p[2 * i]     = (s16)fifo_get(&out_left);
		p[2 * i + 1] = (s16)fifo_get(&out_right);
	}
	Xil_DCacheFlushRange((INTPTR)p, PACKET_BYTES);
	XUsbPs_EpBufferSend((XUsbPs *)InstancePtr->PrivateData, ISO_EP,
			    (u8 *)p, PACKET_BYTES);
	TxNext = (TxNext + 1) % TX_BUFS;
}

static void Ep0EventHandler(void *CallBackRef, u8 EpNum, u8 EventType)
{
	XUsbPs *InstancePtr = (XUsbPs *)CallBackRef;
	XUsbPs_SetupData SetupData;
	u8 *BufferPtr;
	u32 BufferLen, Handle;

	switch (EventType) {
	case XUSBPS_EP_EVENT_SETUP_DATA_RECEIVED:
		if (XUsbPs_EpGetSetupData(InstancePtr, EpNum, &SetupData) == XST_SUCCESS)
			(void)XUsbPs_Ch9HandleSetupPacket(InstancePtr, &SetupData);
		break;
	case XUSBPS_EP_EVENT_DATA_RX:
		if (XUsbPs_EpBufferReceive(InstancePtr, EpNum, &BufferPtr,
					   &BufferLen, &Handle) == XST_SUCCESS)
			XUsbPs_EpBufferRelease(Handle);
		break;
	default:
		break;
	}
}

int audio_init(void)
{
	static XUsbPs_DeviceConfig DeviceConfig;   /* the driver keeps using it */
	Usb_Config *ConfigPtr;
	s32 Status;

	ConfigPtr = XUsbPs_LookupConfig(XPS_USB0_BASEADDR);
	if (ConfigPtr == NULL)
		return XST_FAILURE;
	PrivateData.AppData = &UsbInstance;
	UsbInstance.PrivateData = &PrivateData;
	Status = XUsbPs_CfgInitialize(&PrivateData, ConfigPtr, ConfigPtr->BaseAddress);
	if (Status != XST_SUCCESS)
		return Status;

	memset(&DeviceConfig, 0, sizeof(DeviceConfig));
	DeviceConfig.EpCfg[0].Out.Type = XUSBPS_EP_TYPE_CONTROL;
	DeviceConfig.EpCfg[0].Out.NumBufs = 2;
	DeviceConfig.EpCfg[0].Out.BufSize = 64;
	DeviceConfig.EpCfg[0].Out.MaxPacketSize = 64;
	DeviceConfig.EpCfg[0].In.Type = XUSBPS_EP_TYPE_CONTROL;
	DeviceConfig.EpCfg[0].In.NumBufs = 2;
	DeviceConfig.EpCfg[0].In.MaxPacketSize = 64;
	DeviceConfig.EpCfg[1].Out.Type = XUSBPS_EP_TYPE_ISOCHRONOUS;
	DeviceConfig.EpCfg[1].Out.NumBufs = 16;
	DeviceConfig.EpCfg[1].Out.BufSize = 1024;
	DeviceConfig.EpCfg[1].Out.MaxPacketSize = 1024;
	DeviceConfig.EpCfg[1].In.Type = XUSBPS_EP_TYPE_ISOCHRONOUS;
	DeviceConfig.EpCfg[1].In.NumBufs = 16;
	DeviceConfig.EpCfg[1].In.MaxPacketSize = 1024;
	DeviceConfig.NumEndpoints = 2;

	memset(Buffer, 0, MEMORY_SIZE);
	Xil_DCacheFlushRange((INTPTR)Buffer, MEMORY_SIZE);
	DeviceConfig.DMAMemPhys = (u32)Buffer;
	Status = XUsbPs_ConfigureDevice(&PrivateData, &DeviceConfig);
	if (Status != XST_SUCCESS)
		return Status;

	XUsbPs_EpSetHandler(&PrivateData, 0, XUSBPS_EP_DIRECTION_OUT,
			    (XUsbPs_EpHandlerFunc)Ep0EventHandler, &PrivateData);
	XUsbPs_EpSetIsoHandler(&PrivateData, ISO_EP, XUSBPS_EP_DIRECTION_IN, IsoInHandler);
	XUsbPs_EpSetIsoHandler(&PrivateData, ISO_EP, XUSBPS_EP_DIRECTION_OUT, IsoOutHandler);

	Status = XSetupInterruptSystem(&PrivateData, &XUsbPs_IntrHandler,
				       ConfigPtr->IntrId, ConfigPtr->IntrParent,
				       XINTERRUPT_DEFAULT_PRIORITY);
	if (Status != XST_SUCCESS)
		return Status;
	XUsbPs_IntrEnable(&PrivateData, XUSBPS_IXR_UR_MASK | XUSBPS_IXR_UI_MASK);

	XUsbPs_Start(&PrivateData);         /* the PC sees the device now */
	return XST_SUCCESS;
}
