// SPDX-License-Identifier: GPL-2.0
/* Task 2: count KEY presses (interrupt driven) and show the count in decimal
 * on the seven-segment displays HEX5..HEX0 (leading zeros blanked).
 * The current count is also readable in /sys/module/key_counter/parameters/count. */
#include <linux/module.h>
#include <linux/init.h>
#include <linux/interrupt.h>
#include <linux/io.h>
#include <linux/of.h>
#include <linux/of_irq.h>
#include <linux/spinlock.h>
#include "address_map_zynq.h"

static unsigned int count;
module_param(count, uint, 0444);
MODULE_PARM_DESC(count, "number of KEY presses since the module was loaded");

static void __iomem *LW_virtual;
static volatile int __iomem *KEY_ptr;
static volatile int __iomem *HEX3_HEX0_ptr;
static volatile int __iomem *HEX5_HEX4_ptr;
static unsigned int irq_num;
static DEFINE_SPINLOCK(count_lock);

/* segment patterns for 0..9, bit 0 = segment a ... bit 6 = segment g */
static const u8 seg7[10] = {
	0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F
};

static void show_count(unsigned int value)
{
	u8 digit[6] = { 0 };
	int i;

	value %= 1000000;
	for (i = 0; i < 6; i++) {
		digit[i] = seg7[value % 10];
		value /= 10;
		if (value == 0)
			break;                 /* higher digits stay blank */
	}
	iowrite32(digit[0] | digit[1] << 8 | digit[2] << 16 | digit[3] << 24, HEX3_HEX0_ptr);
	iowrite32(digit[4] | digit[5] << 8, HEX5_HEX4_ptr);
}

static irqreturn_t key_irq(int irq, void *dev_id)
{
	unsigned int pressed = ioread32(KEY_ptr + KEYPIO_EDGECAPTURE) & KEY_ALL;

	iowrite32(pressed, KEY_ptr + KEYPIO_EDGECAPTURE);   /* acknowledge */
	if (pressed) {
		spin_lock(&count_lock);
		count += hweight32(pressed);
		show_count(count);
		spin_unlock(&count_lock);
	}
	return IRQ_HANDLED;
}

static int __init key_counter_init(void)
{
	struct device_node *np;
	int ret;

	np = of_find_compatible_node(NULL, NULL, "kpi,de1-io");
	if (!np)
		return -ENODEV;
	irq_num = irq_of_parse_and_map(np, 0);
	of_node_put(np);
	if (!irq_num)
		return -EINVAL;

	LW_virtual = ioremap(LW_BRIDGE_BASE, LW_BRIDGE_SPAN);
	if (!LW_virtual)
		return -ENOMEM;
	KEY_ptr       = LW_virtual + KEY_BASE;
	HEX3_HEX0_ptr = LW_virtual + HEX3_HEX0_BASE;
	HEX5_HEX4_ptr = LW_virtual + HEX5_HEX4_BASE;

	count = 0;
	show_count(0);
	iowrite32(KEY_ALL, KEY_ptr + KEYPIO_EDGECAPTURE);
	iowrite32(KEY_ALL, KEY_ptr + KEYPIO_INTMASK);

	ret = request_irq(irq_num, key_irq, 0, "key_counter", NULL);
	if (ret) {
		iowrite32(0, KEY_ptr + KEYPIO_INTMASK);
		iounmap(LW_virtual);
		return ret;
	}
	pr_info("key_counter: loaded, irq %u\n", irq_num);
	return 0;
}

static void __exit key_counter_exit(void)
{
	iowrite32(0, KEY_ptr + KEYPIO_INTMASK);
	free_irq(irq_num, NULL);
	iowrite32(0, HEX3_HEX0_ptr);
	iowrite32(0, HEX5_HEX4_ptr);
	iounmap(LW_virtual);
	pr_info("key_counter: removed after %u presses\n", count);
}

module_init(key_counter_init);
module_exit(key_counter_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Lab 7 task 2: KEY press counter on HEX displays");
