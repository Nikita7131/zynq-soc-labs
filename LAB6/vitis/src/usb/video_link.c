/* video_link.c - frames from the PC over USB (CDC-ACM) into the video input of the PL.
 * USB part: based on xusbps_intr_example of the usbps driver (Xilinx/AMD, MIT license). */
#include <string.h>
#include "xparameters.h"
#include "xusbps.h"
#include "xusbps_ch9.h"
#include "xil_cache.h"
#include "xil_io.h"
#include "xinterrupt_wrap.h"
#include "xil_exception.h"
#include "video_link.h"

#define VIDEO_SYS       0x43C80000
#define VIDEO_IN_DATA   (VIDEO_SYS + 0x100)
#define VIDEO_IN_FRAME  (VIDEO_SYS + 0x104)
#define VIDEO_IN_CTRL   (VIDEO_SYS + 0x06C)
#define EDGE_CTRL       (VIDEO_SYS + 0x070)
#define EDGE_SET        (VIDEO_SYS + 0x074)
#define VIDEO_COUNT     (VIDEO_SYS + 0x108)
#define PIXEL_BUF       (VIDEO_SYS + 0x40000)
#define FRAME_BYTES     (320 * 240 * 2)

static XUsbPs Usb;
static XUsbPs_DeviceConfig DeviceConfig;            /* the driver keeps using it */
static u8 DmaMem[64 * 1024] ALIGNMENT_CACHELINE;    /* endpoint descriptors and buffers */

/* ------------------------------------------------------------------ stream parser */
static u32  magic;          /* last 4 bytes while looking for a command */
static int  in_frame;       /* bytes of the frame still to come */
static u32  word;           /* collected bytes of the current pixel pair */
static int  nbytes;
static volatile int key;    /* last "KEY" character */
static int  want_key;

/* ------------------------------------------------------------------ read-back */
static u8   OutBuf[8 + FRAME_BYTES] ALIGNMENT_CACHELINE;
static u32  out_len, out_pos;
static volatile int sending;

static void send_next(void)
{
	u32 n = out_len - out_pos;

	if (n == 0) {
		sending = 0;
		return;
	}
	if (n > 16 * 1024)
		n = 16 * 1024;
	if (XUsbPs_EpBufferSend(&Usb, 1, OutBuf + out_pos, n) == XST_SUCCESS)
		out_pos += n;
}

static void start_readback(void)
{
	u32 i, *p = (u32 *)(OutBuf + 8);

	if (sending)
		return;
	memcpy(OutBuf, "OUT0", 4);
	*(u32 *)(OutBuf + 4) = (Xil_In32(VIDEO_IN_CTRL) & 4 ? 1 : 0) |
	                       (Xil_In32(EDGE_CTRL) & 1) << 1 |
	                       (Xil_In32(EDGE_SET) & 0xFFF) << 8 |
	                       ((Xil_In32(VIDEO_COUNT) >> 16) & 0xFFF) << 20;   /* frames received */
	for (i = 0; i < FRAME_BYTES / 4; i++)
		p[i] = Xil_In32(PIXEL_BUF + 4 * i);
	Xil_DCacheFlushRange((INTPTR)OutBuf, sizeof(OutBuf));
	out_len = sizeof(OutBuf);
	out_pos = 0;
	sending = 1;
	send_next();
}

static void parse(const u8 *p, u32 n)
{
	while (n--) {
		u8 c = *p++;

		if (in_frame) {                     /* pixels: 4 bytes = 2 pixels */
			word |= (u32)c << (8 * nbytes);
			if (++nbytes == 4) {
				Xil_Out32(VIDEO_IN_DATA, word);
				word = 0;
				nbytes = 0;
			}
			in_frame--;
			continue;
		}
		if (want_key) {
			key = c;
			want_key = 0;
			continue;
		}
		magic = (magic << 8) | c;
		if (magic == 0x46524D30) {          /* "FRM0" */
			Xil_Out32(VIDEO_IN_FRAME, 1);
			in_frame = FRAME_BYTES;
			word = 0;
			nbytes = 0;
			magic = 0;
		} else if (magic == 0x47455430) {   /* "GET0" */
			start_readback();
			magic = 0;
		} else if ((magic & 0xFFFFFF) == 0x4B4559) {   /* "KEY" */
			want_key = 1;
			magic = 0;
		}
	}
}

int link_key(void)
{
	int k;

	if (!key)
		return 0;
	/* read and clear with the interrupts off: a key that the USB interrupt writes
	 * between the two would be lost */
	Xil_ExceptionDisable();
	k = key;
	key = 0;
	Xil_ExceptionEnable();
	return k;
}

/* ------------------------------------------------------------------ USB events */
static void Ep0Handler(void *CallBackRef, u8 EpNum, u8 EventType, void *Data)
{
	XUsbPs *Inst = (XUsbPs *)CallBackRef;
	XUsbPs_SetupData SetupData;
	u8 *Buf;
	u32 Len, Handle;
	(void)Data;

	if (EventType == XUSBPS_EP_EVENT_SETUP_DATA_RECEIVED) {
		if (XUsbPs_EpGetSetupData(Inst, EpNum, &SetupData) == XST_SUCCESS)
			(void)XUsbPs_Ch9HandleSetupPacket(Inst, &SetupData);
	} else if (EventType == XUSBPS_EP_EVENT_DATA_RX) {
		if (XUsbPs_EpBufferReceive(Inst, EpNum, &Buf, &Len, &Handle) == XST_SUCCESS)
			XUsbPs_EpBufferRelease(Handle);
	}
}

static void Ep1Handler(void *CallBackRef, u8 EpNum, u8 EventType, void *Data)
{
	XUsbPs *Inst = (XUsbPs *)CallBackRef;
	u8 *Buf;
	u32 Len, Handle;
	(void)Data;

	if (EventType == XUSBPS_EP_EVENT_DATA_RX) {
		/* one interrupt may stand for several received packets: take them all,
		 * otherwise the last one (e.g. a short command) waits for the next packet.
		 * The controller wrote them by DMA: drop the cached copy first. */
		while (XUsbPs_EpBufferReceive(Inst, EpNum, &Buf, &Len, &Handle) == XST_SUCCESS) {
			Xil_DCacheInvalidateRange((INTPTR)Buf, DCACHE_INVALIDATE_SIZE(Len));
			parse(Buf, Len);
			XUsbPs_EpBufferRelease(Handle);
		}
	} else if (EventType == XUSBPS_EP_EVENT_DATA_TX) {
		send_next();
	}
}

int video_link_init(void)
{
	XUsbPs_Config *Cfg;
	int Status;

	Cfg = XUsbPs_LookupConfig(XPS_USB0_BASEADDR);
	if (Cfg == NULL)
		return XST_FAILURE;
	Status = XUsbPs_CfgInitialize(&Usb, Cfg, Cfg->BaseAddress);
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
	DeviceConfig.EpCfg[1].Out.Type = XUSBPS_EP_TYPE_BULK;
	DeviceConfig.EpCfg[1].Out.NumBufs = 16;
	DeviceConfig.EpCfg[1].Out.BufSize = 512;
	DeviceConfig.EpCfg[1].Out.MaxPacketSize = 512;
	DeviceConfig.EpCfg[1].In.Type = XUSBPS_EP_TYPE_BULK;
	DeviceConfig.EpCfg[1].In.NumBufs = 16;
	DeviceConfig.EpCfg[1].In.MaxPacketSize = 512;
	DeviceConfig.EpCfg[2].Out.Type = XUSBPS_EP_TYPE_NONE;
	DeviceConfig.EpCfg[2].In.Type = XUSBPS_EP_TYPE_INTERRUPT;
	DeviceConfig.EpCfg[2].In.NumBufs = 2;
	DeviceConfig.EpCfg[2].In.MaxPacketSize = 16;
	DeviceConfig.NumEndpoints = 3;
	memset(DmaMem, 0, sizeof(DmaMem));
	Xil_DCacheFlushRange((INTPTR)DmaMem, sizeof(DmaMem));
	DeviceConfig.DMAMemPhys = (u32)DmaMem;
	Status = XUsbPs_ConfigureDevice(&Usb, &DeviceConfig);
	if (Status != XST_SUCCESS)
		return Status;

	XUsbPs_EpSetHandler(&Usb, 0, XUSBPS_EP_DIRECTION_OUT, Ep0Handler, &Usb);
	XUsbPs_EpSetHandler(&Usb, 1, XUSBPS_EP_DIRECTION_OUT, Ep1Handler, &Usb);
	XUsbPs_EpSetHandler(&Usb, 1, XUSBPS_EP_DIRECTION_IN, Ep1Handler, &Usb);

	Status = XSetupInterruptSystem(&Usb, &XUsbPs_IntrHandler, Cfg->IntrId,
				       Cfg->IntrParent, XINTERRUPT_DEFAULT_PRIORITY);
	if (Status != XST_SUCCESS)
		return Status;
	XUsbPs_IntrEnable(&Usb, XUSBPS_IXR_UR_MASK | XUSBPS_IXR_UI_MASK);
	XUsbPs_Start(&Usb);
	return XST_SUCCESS;
}
