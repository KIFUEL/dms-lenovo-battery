#!/bin/bash
echo 'KERNEL=="VPC2004:00", SUBSYSTEM=="platform", RUN+="/bin/chmod a+w /sys/bus/platform/devices/VPC2004:00/conservation_mode"' > /etc/udev/rules.d/99-lenovo-conservation.rules
udevadm control --reload-rules
udevadm trigger
echo "¡Regla aplicada con éxito!"
