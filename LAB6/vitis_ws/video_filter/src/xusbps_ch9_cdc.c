/* xusbps_ch9_cdc.c - USB descriptors and requests of the Lab 6 board:
 * a CDC-ACM device ("virtual COM port", /dev/ttyACM0 on Linux, no driver needed).
 *   interface 0: communication class, EP2 IN interrupt (notifications, unused)
 *   interface 1: data class, EP1 OUT / EP1 IN bulk 512 bytes (High Speed)
 * The functions are the ones the chapter 9 code of the usbps examples
 * (xusbps_ch9.c) calls for a particular device. */
#include <string.h>
#include "xparameters.h"
#include "xusbps.h"
#include "xusbps_ch9.h"

#define VID 0x03FD          /* Xilinx */
#define PID 0x0300

static const u8 DevDesc[18] = {
	18, 0x01, 0x00, 0x02,   /* USB 2.0 */
	0x02, 0x00, 0x00,       /* class CDC */
	64,                     /* EP0 max packet */
	VID & 0xFF, VID >> 8, PID & 0xFF, PID >> 8,
	0x00, 0x01,             /* bcdDevice 1.00 */
	1, 2, 3,                /* strings: manufacturer, product, serial */
	1                       /* one configuration */
};

#define CFG_LEN (9 + 9 + 5 + 5 + 4 + 5 + 7 + 9 + 7 + 7)
static const u8 CfgDesc[CFG_LEN] = {
	9, 0x02, CFG_LEN, 0, 2, 1, 0, 0xC0, 50,          /* configuration, 2 interfaces */
	/* interface 0: communication, abstract control model */
	9, 0x04, 0, 0, 1, 0x02, 0x02, 0x01, 0,
	5, 0x24, 0x00, 0x10, 0x01,                       /* header, CDC 1.10 */
	5, 0x24, 0x01, 0x00, 1,                          /* call management, data interface 1 */
	4, 0x24, 0x02, 0x02,                             /* ACM: line coding requests */
	5, 0x24, 0x06, 0, 1,                             /* union: master 0, slave 1 */
	7, 0x05, 0x82, 0x03, 16, 0, 9,                   /* EP2 IN interrupt, 16 bytes */
	/* interface 1: data */
	9, 0x04, 1, 0, 2, 0x0A, 0x00, 0x00, 0,
	7, 0x05, 0x01, 0x02, 0x00, 0x02, 0,              /* EP1 OUT bulk 512 */
	7, 0x05, 0x81, 0x02, 0x00, 0x02, 0               /* EP1 IN bulk 512 */
};

u32 XUsbPs_Ch9SetupDevDescReply(u8 *BufPtr, u32 BufLen)
{
	if (!BufPtr || BufLen < sizeof(DevDesc))
		return 0;
	memcpy(BufPtr, DevDesc, sizeof(DevDesc));
	return sizeof(DevDesc);
}

u32 XUsbPs_Ch9SetupCfgDescReply(u8 *BufPtr, u32 BufLen)
{
	if (!BufPtr || BufLen < sizeof(CfgDesc))
		return 0;
	memcpy(BufPtr, CfgDesc, sizeof(CfgDesc));
	return sizeof(CfgDesc);
}

u32 XUsbPs_Ch9SetupStrDescReply(u8 *BufPtr, u32 BufLen, u8 Index)
{
	static const char *Strings[] = {
		"", "KPI RE-61mn", "Smart ZYNQ Lab6 Video", "LAB6-0001"
	};
	u8 desc[128];
	u32 i, n;

	if (!BufPtr || Index >= sizeof(Strings) / sizeof(Strings[0]))
		return 0;
	if (Index == 0) {
		desc[0] = 4; desc[1] = 0x03; desc[2] = 0x09; desc[3] = 0x04;   /* English (US) */
	} else {
		n = strlen(Strings[Index]);
		desc[0] = 2 + 2 * n; desc[1] = 0x03;
		for (i = 0; i < n; i++) {
			desc[2 + 2 * i] = Strings[Index][i];
			desc[3 + 2 * i] = 0;
		}
	}
	if (desc[0] > BufLen)
		return 0;
	memcpy(BufPtr, desc, desc[0]);
	return desc[0];
}

void XUsbPs_SetConfiguration(XUsbPs *InstancePtr, int ConfigIdx)
{
	if (ConfigIdx != 1)
		return;
	XUsbPs_EpEnable(InstancePtr, 1, XUSBPS_EP_DIRECTION_OUT);
	XUsbPs_EpEnable(InstancePtr, 1, XUSBPS_EP_DIRECTION_IN);
	XUsbPs_EpEnable(InstancePtr, 2, XUSBPS_EP_DIRECTION_IN);
	XUsbPs_SetBits(InstancePtr, XUSBPS_EPCR1_OFFSET,
		       XUSBPS_EPCR_TXT_BULK_MASK | XUSBPS_EPCR_RXT_BULK_MASK |
		       XUSBPS_EPCR_TXR_MASK | XUSBPS_EPCR_RXR_MASK);
	XUsbPs_SetBits(InstancePtr, XUSBPS_EPCR2_OFFSET,
		       XUSBPS_EPCR_TXT_INTR_MASK | XUSBPS_EPCR_TXR_MASK);
	XUsbPs_EpPrime(InstancePtr, 1, XUSBPS_EP_DIRECTION_OUT);
}

void XUsbPs_SetConfigurationApp(XUsbPs *InstancePtr, XUsbPs_SetupData *SetupData)
{
	(void)InstancePtr;
	(void)SetupData;
}

void XUsbPs_SetInterfaceHandler(XUsbPs *InstancePtr, XUsbPs_SetupData *SetupData)
{
	(void)InstancePtr;
	(void)SetupData;
}

/* CDC-ACM class requests: the line coding is only stored (the "COM port" has no
 * real baud rate, the data go over USB at its own speed) */
#define SET_LINE_CODING        0x20
#define GET_LINE_CODING        0x21
#define SET_CONTROL_LINE_STATE 0x22

static u8 LineCoding[8] ALIGNMENT_CACHELINE = { 0x00, 0xC2, 0x01, 0x00, 0, 0, 8 };   /* 115200 8N1 */
static u8 Reply[64] ALIGNMENT_CACHELINE;

void XUsbPs_ClassReq(XUsbPs *InstancePtr, XUsbPs_SetupData *SetupData)
{
	switch (SetupData->bRequest) {
	case SET_LINE_CODING:
		XUsbPs_EpDataBufferReceive(InstancePtr, 0, Reply, 7);
		XUsbPs_EpBufferSend(InstancePtr, 0, NULL, 0);
		break;
	case GET_LINE_CODING:
		memcpy(Reply, LineCoding, 7);
		XUsbPs_EpBufferSend(InstancePtr, 0, Reply, SetupData->wLength < 7 ? SetupData->wLength : 7);
		break;
	case SET_CONTROL_LINE_STATE:
	default:
		XUsbPs_EpBufferSend(InstancePtr, 0, NULL, 0);
		break;
	}
}
