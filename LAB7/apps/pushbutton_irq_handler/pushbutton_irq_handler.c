// SPDX-License-Identifier: GPL-2.0
/* Pushbutton interrupt handler: every KEY press increments the value on LEDR.
 * Port of the DE1-SoC tutorial module. Differences: the lightweight bridge is at
 * 0x43C00000 and the IRQ number comes from the device tree ("kpi,de1-io") instead
 * of the fixed DE1-SoC IRQ 73. */
#include <linux/module.h>
#include <linux/init.h>
#include <linux/interrupt.h>
#include <linux/io.h>
#include <linux/of.h>
#include <linux/of_irq.h>
#include "address_map_zynq.h"

static void __iomem *LW_virtual;
static volatile int __iomem *LEDR_ptr;
static volatile int __iomem *KEY_ptr;
static unsigned int irq_num;

static irqreturn_t irq_handler(int irq, void *dev_id)
{
	iowrite32(ioread32(LEDR_ptr) + 1, LEDR_ptr);

	/* clear the edgecapture register (clears the interrupt) */
	iowrite32(KEY_ALL, KEY_ptr + KEYPIO_EDGECAPTURE);
	return IRQ_HANDLED;
}

static int __init initialize_pushbutton_handler(void)
{
	struct device_node *np;
	int ret;

	np = of_find_compatible_node(NULL, NULL, "kpi,de1-io");
	if (!np) {
		pr_err("pushbutton_irq_handler: no kpi,de1-io node in device tree\n");
		return -ENODEV;
	}
	irq_num = irq_of_parse_and_map(np, 0);
	of_node_put(np);
	if (!irq_num)
		return -EINVAL;

	LW_virtual = ioremap(LW_BRIDGE_BASE, LW_BRIDGE_SPAN);
	if (!LW_virtual)
		return -ENOMEM;
	LEDR_ptr = LW_virtual + LEDR_BASE;
	KEY_ptr  = LW_virtual + KEY_BASE;

	iowrite32(0x200, LEDR_ptr);                    /* turn on the leftmost LED */
	iowrite32(KEY_ALL, KEY_ptr + KEYPIO_EDGECAPTURE);     /* clear stale presses */
	iowrite32(KEY_ALL, KEY_ptr + KEYPIO_INTMASK);         /* enable interrupts for all KEYs */

	ret = request_irq(irq_num, irq_handler, 0, "pushbutton_irq_handler", NULL);
	if (ret) {
		iowrite32(0, KEY_ptr + KEYPIO_INTMASK);
		iounmap(LW_virtual);
		return ret;
	}
	pr_info("pushbutton_irq_handler: loaded, irq %u\n", irq_num);
	return 0;
}

static void __exit cleanup_pushbutton_handler(void)
{
	iowrite32(0, KEY_ptr + KEYPIO_INTMASK);
	free_irq(irq_num, NULL);
	iowrite32(0, LEDR_ptr);
	iounmap(LW_virtual);
	pr_info("pushbutton_irq_handler: removed\n");
}

module_init(initialize_pushbutton_handler);
module_exit(cleanup_pushbutton_handler);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("DE1-SoC pushbutton IRQ tutorial ported to Smart ZYNQ SP");
