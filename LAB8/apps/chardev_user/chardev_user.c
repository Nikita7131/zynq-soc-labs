/* chardev_user: user program that talks to /dev/chardev (Fig. 3 of the tutorial):
 * reads the message, writes a new one typed by the user, reads it back. */
#include <stdio.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>

#define BYTES 256

int main(void)
{
	int fd, n;
	char buffer[BYTES];
	char new_msg[BYTES];

	if ((fd = open("/dev/chardev", O_RDWR)) == -1) {
		printf("Error opening /dev/chardev\n");
		return -1;
	}
	n = read(fd, buffer, BYTES - 1);
	buffer[n > 0 ? n : 0] = '\0';
	printf("Read from /dev/chardev: %s", buffer);

	printf("New message: ");
	fflush(stdout);
	if (fgets(new_msg, BYTES, stdin) != NULL) {
		write(fd, new_msg, strlen(new_msg));
		close(fd);                                  /* reopen: the offset starts at 0 */
		fd = open("/dev/chardev", O_RDWR);
		n = read(fd, buffer, BYTES - 1);
		buffer[n > 0 ? n : 0] = '\0';
		printf("Read from /dev/chardev: %s", buffer);
	}
	close(fd);
	return 0;
}
