// SPDX-License-Identifier: GPL-2.0
/* Task 2: real-time clock driver MM:SS:DD (minutes, seconds, hundredths) counted by
 * the FPGA Timer0 interrupt every 10 ms. The time is shown on HEX5..HEX0
 * (MM on HEX5-4, SS on HEX3-2, DD on HEX1-0; the TM1637 indicator shows SS DD)
 * and through the character device /dev/rtc_clock:
 *   cat /dev/rtc_clock                 -> "MM:SS:DD"
 *   echo 12:34:56 > /dev/rtc_clock     set the time
 *   echo stop > /dev/rtc_clock, echo run > /dev/rtc_clock */
#include <linux/module.h>
#include <linux/init.h>
#include <linux/interrupt.h>
#include <linux/io.h>
#include <linux/of.h>
#include <linux/of_irq.h>
#include <linux/fs.h>
#include <linux/cdev.h>
#include <linux/device.h>
#include <linux/uaccess.h>
#include <linux/spinlock.h>
#include "address_map_zynq.h"

#define DEVICE_NAME "rtc_clock"
#define TICK_HZ     100                       /* 10 ms */

static void __iomem *LW_virtual;
static volatile int __iomem *TIMER_ptr, *HEX3_HEX0_ptr, *HEX5_HEX4_ptr;
static unsigned int timer_irq;
static unsigned int hundredths;                /* 0 .. 60*60*100 - 1 (MM:SS:DD wraps at 60 min) */
static bool running = true;
static DEFINE_SPINLOCK(lock);

static dev_t dev_no;
static struct cdev *rtc_cdev;
static struct class *rtc_class;

static const u8 seg7[10] = { 0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F };

static void show_time(unsigned int t)
{
	unsigned int mm = t / 6000, ss = (t / 100) % 60, dd = t % 100;

	iowrite32(seg7[ss / 10] << 24 | seg7[ss % 10] << 16 | seg7[dd / 10] << 8 | seg7[dd % 10],
		  HEX3_HEX0_ptr);
	iowrite32(seg7[mm / 10] << 8 | seg7[mm % 10], HEX5_HEX4_ptr);
}

static irqreturn_t timer_isr(int irq, void *dev_id)
{
	iowrite32(0, TIMER_ptr + TIMER_STATUS);   /* clear TO first */
	spin_lock(&lock);
	if (running) {
		hundredths = (hundredths + 1) % (60 * 60 * 100);
		show_time(hundredths);
	}
	spin_unlock(&lock);
	return IRQ_HANDLED;
}

static ssize_t rtc_read(struct file *filp, char __user *buffer, size_t length, loff_t *offset)
{
	char msg[16];
	unsigned int t;
	size_t bytes;

	spin_lock_irq(&lock);
	t = hundredths;
	spin_unlock_irq(&lock);
	snprintf(msg, sizeof(msg), "%02u:%02u:%02u\n", t / 6000, (t / 100) % 60, t % 100);
	if (*offset >= strlen(msg))
		return 0;
	bytes = min(length, strlen(msg) - (size_t)*offset);
	if (copy_to_user(buffer, msg + *offset, bytes))
		return -EFAULT;
	*offset += bytes;
	return bytes;
}

static ssize_t rtc_write(struct file *filp, const char __user *buffer, size_t length, loff_t *offset)
{
	char cmd[16] = { 0 };
	unsigned int mm, ss, dd;

	if (copy_from_user(cmd, buffer, min(length, sizeof(cmd) - 1)))
		return -EFAULT;
	spin_lock_irq(&lock);
	if (!strncmp(cmd, "stop", 4))
		running = false;
	else if (!strncmp(cmd, "run", 3))
		running = true;
	else if (sscanf(cmd, "%u:%u:%u", &mm, &ss, &dd) == 3 && mm < 60 && ss < 60 && dd < 100) {
		hundredths = mm * 6000 + ss * 100 + dd;
		show_time(hundredths);
	} else {
		spin_unlock_irq(&lock);
		return -EINVAL;
	}
	spin_unlock_irq(&lock);
	return length;
}

static const struct file_operations fops = {
	.owner = THIS_MODULE,
	.read  = rtc_read,
	.write = rtc_write,
};

static int __init rtc_init(void)
{
	struct device_node *np;
	u32 period = TIMER_CLOCK_HZ / TICK_HZ - 1;
	int ret;

	np = of_find_compatible_node(NULL, NULL, "kpi,de1-io");
	if (!np)
		return -ENODEV;
	timer_irq = irq_of_parse_and_map(np, 1);
	of_node_put(np);
	if (!timer_irq)
		return -EINVAL;

	LW_virtual = ioremap(LW_BRIDGE_BASE, LW_BRIDGE_SPAN);
	if (!LW_virtual)
		return -ENOMEM;
	TIMER_ptr     = LW_virtual + TIMER0_BASE;
	HEX3_HEX0_ptr = LW_virtual + HEX3_HEX0_BASE;
	HEX5_HEX4_ptr = LW_virtual + HEX5_HEX4_BASE;

	ret = alloc_chrdev_region(&dev_no, 0, 1, DEVICE_NAME);
	if (ret)
		goto err_map;
	rtc_class = class_create(DEVICE_NAME);
	if (IS_ERR(rtc_class)) {
		ret = PTR_ERR(rtc_class);
		goto err_region;
	}
	rtc_cdev = cdev_alloc();
	rtc_cdev->ops = &fops;
	rtc_cdev->owner = THIS_MODULE;
	ret = cdev_add(rtc_cdev, dev_no, 1);
	if (ret)
		goto err_class;
	device_create(rtc_class, NULL, dev_no, NULL, DEVICE_NAME);

	show_time(0);
	iowrite32(period & 0xFFFF, TIMER_ptr + TIMER_PERIODL);
	iowrite32(period >> 16, TIMER_ptr + TIMER_PERIODH);
	iowrite32(0, TIMER_ptr + TIMER_STATUS);
	ret = request_irq(timer_irq, timer_isr, 0, "rtc_clock timer", NULL);
	if (ret)
		goto err_dev;
	iowrite32(TIMER_ITO | TIMER_CONT | TIMER_START, TIMER_ptr + TIMER_CONTROL);
	pr_info("rtc_clock: /dev/%s, timer irq %u, tick %u Hz\n", DEVICE_NAME, timer_irq, TICK_HZ);
	return 0;

err_dev:
	device_destroy(rtc_class, dev_no);
	cdev_del(rtc_cdev);
err_class:
	class_destroy(rtc_class);
err_region:
	unregister_chrdev_region(dev_no, 1);
err_map:
	iounmap(LW_virtual);
	return ret;
}

static void __exit rtc_exit(void)
{
	iowrite32(TIMER_STOP, TIMER_ptr + TIMER_CONTROL);
	iowrite32(0, TIMER_ptr + TIMER_STATUS);
	free_irq(timer_irq, NULL);
	device_destroy(rtc_class, dev_no);
	cdev_del(rtc_cdev);
	class_destroy(rtc_class);
	unregister_chrdev_region(dev_no, 1);
	iowrite32(0, HEX3_HEX0_ptr);
	iowrite32(0, HEX5_HEX4_ptr);
	iounmap(LW_virtual);
}

module_init(rtc_init);
module_exit(rtc_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Lab 8 task 2: MM:SS:DD clock on HEX driven by the FPGA timer");
