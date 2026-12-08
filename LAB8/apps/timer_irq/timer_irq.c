// SPDX-License-Identifier: GPL-2.0
/* timer_irq: FPGA Timer0 interrupt once per second, the handler counts seconds on LEDR.
 * As on DE1-SoC the timer is at LW bridge + 0x2000; its IRQ number is the second
 * interrupt of the "kpi,de1-io" node (IRQ_F2P[1] = GIC 62) instead of the fixed 72. */
#include <linux/module.h>
#include <linux/init.h>
#include <linux/interrupt.h>
#include <linux/io.h>
#include <linux/of.h>
#include <linux/of_irq.h>
#include "address_map_zynq.h"

static void __iomem *LW_virtual;
static volatile int __iomem *LEDR_ptr;
static volatile int __iomem *TIMER_ptr;
static unsigned int INTERVAL_TIMER_IRQ;

static irqreturn_t irq_handler(int irq, void *dev_id)
{
	iowrite32(0, TIMER_ptr + TIMER_STATUS);              /* clear TO first */
	iowrite32(ioread32(LEDR_ptr) + 1, LEDR_ptr);         /* one more second */
	return IRQ_HANDLED;
}

static int __init initialize_timer_handler(void)
{
	struct device_node *np;
	u32 period = TIMER_CLOCK_HZ - 1;                     /* 1 s at 100 MHz */
	int ret;

	np = of_find_compatible_node(NULL, NULL, "kpi,de1-io");
	if (!np)
		return -ENODEV;
	INTERVAL_TIMER_IRQ = irq_of_parse_and_map(np, 1);    /* interrupt 1 = timer */
	of_node_put(np);
	if (!INTERVAL_TIMER_IRQ)
		return -EINVAL;

	LW_virtual = ioremap(LW_BRIDGE_BASE, LW_BRIDGE_SPAN);
	if (!LW_virtual)
		return -ENOMEM;
	LEDR_ptr  = LW_virtual + LEDR_BASE;
	TIMER_ptr = LW_virtual + TIMER0_BASE;

	iowrite32(0, LEDR_ptr);
	iowrite32(period & 0xFFFF, TIMER_ptr + TIMER_PERIODL);
	iowrite32(period >> 16, TIMER_ptr + TIMER_PERIODH);
	iowrite32(0, TIMER_ptr + TIMER_STATUS);

	ret = request_irq(INTERVAL_TIMER_IRQ, (irq_handler_t) irq_handler, IRQF_SHARED,
			  "timer irq handler", (void *) (irq_handler));
	if (ret) {
		iounmap(LW_virtual);
		return ret;
	}
	iowrite32(TIMER_ITO | TIMER_CONT | TIMER_START, TIMER_ptr + TIMER_CONTROL);
	pr_info("timer_irq: loaded, irq %u, period %u\n", INTERVAL_TIMER_IRQ, period + 1);
	return 0;
}

static void __exit cleanup_timer_handler(void)
{
	iowrite32(TIMER_STOP, TIMER_ptr + TIMER_CONTROL);
	iowrite32(0, TIMER_ptr + TIMER_STATUS);
	free_irq(INTERVAL_TIMER_IRQ, (void *) irq_handler);
	iowrite32(0, LEDR_ptr);
	iounmap(LW_virtual);
	pr_info("timer_irq: removed\n");
}

module_init(initialize_timer_handler);
module_exit(cleanup_timer_handler);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Lab 8: FPGA Timer0 interrupt, seconds on LEDR");
