// SPDX-License-Identifier: GPL-2.0
/* Task 3: character device /dev/hexdisp - the digits written into it are shown on the
 * seven-segment displays HEX5..HEX0 (the last 6 characters, right aligned; the TM1637
 * indicator shows HEX3..HEX0).  Accepted: 0-9, A-F/a-f, '-', ' '; other characters
 * (the newline of echo, for example) are skipped.
 *   echo 2025 > /dev/hexdisp ; cat /dev/hexdisp */
#include <linux/module.h>
#include <linux/init.h>
#include <linux/io.h>
#include <linux/fs.h>
#include <linux/cdev.h>
#include <linux/device.h>
#include <linux/uaccess.h>
#include <linux/mutex.h>
#include "address_map_zynq.h"

#define DEVICE_NAME "hexdisp"
#define NUM_HEX     6

static void __iomem *LW_virtual;
static volatile int __iomem *HEX3_HEX0_ptr, *HEX5_HEX4_ptr;
static char shown[NUM_HEX + 1];            /* what is on HEX5..HEX0 now */
static DEFINE_MUTEX(lock);

static dev_t dev_no;
static struct cdev *hex_cdev;
static struct class *hex_class;

static int seg7(char c)
{
	static const u8 digits[16] = { 0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07,
				       0x7F, 0x6F, 0x77, 0x7C, 0x39, 0x5E, 0x79, 0x71 };
	if (c >= '0' && c <= '9') return digits[c - '0'];
	if (c >= 'A' && c <= 'F') return digits[c - 'A' + 10];
	if (c >= 'a' && c <= 'f') return digits[c - 'a' + 10];
	if (c == '-') return 0x40;
	if (c == ' ') return 0x00;
	return -1;                             /* not a display character */
}

static void update_hex(void)
{
	u8 d[NUM_HEX];                         /* d[0] = HEX5 ... d[5] = HEX0 */
	int i;

	for (i = 0; i < NUM_HEX; i++)
		d[i] = seg7(shown[i]) < 0 ? 0 : seg7(shown[i]);
	iowrite32(d[0] << 8 | d[1], HEX5_HEX4_ptr);
	iowrite32(d[2] << 24 | d[3] << 16 | d[4] << 8 | d[5], HEX3_HEX0_ptr);
}

static ssize_t hex_read(struct file *filp, char __user *buffer, size_t length, loff_t *offset)
{
	char msg[NUM_HEX + 2];
	size_t bytes;

	mutex_lock(&lock);
	snprintf(msg, sizeof(msg), "%s\n", shown);
	mutex_unlock(&lock);
	if (*offset >= strlen(msg))
		return 0;
	bytes = min(length, strlen(msg) - (size_t)*offset);
	if (copy_to_user(buffer, msg + *offset, bytes))
		return -EFAULT;
	*offset += bytes;
	return bytes;
}

static ssize_t hex_write(struct file *filp, const char __user *buffer, size_t length, loff_t *offset)
{
	char buf[64], keep[NUM_HEX];
	size_t n = min(length, sizeof(buf)), i;
	int k = 0;

	if (copy_from_user(buf, buffer, n))
		return -EFAULT;
	for (i = 0; i < n; i++)                /* keep the display characters only */
		if (seg7(buf[i]) >= 0) {
			if (k == NUM_HEX) {            /* more than 6: keep the last 6 */
				memmove(keep, keep + 1, NUM_HEX - 1);
				k--;
			}
			keep[k++] = buf[i];
		}
	mutex_lock(&lock);
	memset(shown, ' ', NUM_HEX);           /* right aligned */
	memcpy(shown + NUM_HEX - k, keep, k);
	shown[NUM_HEX] = '\0';
	update_hex();
	mutex_unlock(&lock);
	return length;
}

static const struct file_operations fops = {
	.owner = THIS_MODULE,
	.read  = hex_read,
	.write = hex_write,
};

static int __init hexdisp_init(void)
{
	int ret;

	LW_virtual = ioremap(LW_BRIDGE_BASE, LW_BRIDGE_SPAN);
	if (!LW_virtual)
		return -ENOMEM;
	HEX3_HEX0_ptr = LW_virtual + HEX3_HEX0_BASE;
	HEX5_HEX4_ptr = LW_virtual + HEX5_HEX4_BASE;

	ret = alloc_chrdev_region(&dev_no, 0, 1, DEVICE_NAME);
	if (ret)
		goto err_map;
	hex_class = class_create(DEVICE_NAME);
	if (IS_ERR(hex_class)) {
		ret = PTR_ERR(hex_class);
		goto err_region;
	}
	hex_cdev = cdev_alloc();
	hex_cdev->ops = &fops;
	hex_cdev->owner = THIS_MODULE;
	ret = cdev_add(hex_cdev, dev_no, 1);
	if (ret)
		goto err_class;
	device_create(hex_class, NULL, dev_no, NULL, DEVICE_NAME);

	memset(shown, ' ', NUM_HEX);
	shown[NUM_HEX] = '\0';
	update_hex();
	pr_info("hexdisp: /dev/%s major %d\n", DEVICE_NAME, MAJOR(dev_no));
	return 0;

err_class:
	class_destroy(hex_class);
err_region:
	unregister_chrdev_region(dev_no, 1);
err_map:
	iounmap(LW_virtual);
	return ret;
}

static void __exit hexdisp_exit(void)
{
	device_destroy(hex_class, dev_no);
	cdev_del(hex_cdev);
	class_destroy(hex_class);
	unregister_chrdev_region(dev_no, 1);
	iowrite32(0, HEX3_HEX0_ptr);
	iowrite32(0, HEX5_HEX4_ptr);
	iounmap(LW_virtual);
}

module_init(hexdisp_init);
module_exit(hexdisp_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Lab 8 task 3: character device that shows written digits on HEX");
