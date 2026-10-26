# iso/tests/install-vm.ks — the automated installation test for iso/test-vm.sh. NOT part of the image.
#
# It ERASES /dev/vda: in the test VM that is the blank virtual disk made by `iso/test-vm.sh install`, and nothing
# else. Never use it on real hardware. Run inside the live test VM (the live user's password is empty):
#   sudo dbus-run-session -- anaconda --cmdline --kickstart=/tmp/install-vm.ks
#
# Not `liveinst --kickstart=…`: in live-install mode Anaconda ignores a kickstart file and starts the interactive
# installer. Run normally, it installs the live image named by `liveimg` below: the same files a person installing
# from the live session gets.
#
# The serial console on the installed system and the test account exist only so the test can log in and check it.
text
lang en_US.UTF-8
keyboard --vckeymap=us --xlayouts='us'
timezone UTC --utc
ignoredisk --only-use=vda
zerombr
clearpart --all --initlabel --drives=vda
autopart --type=btrfs
bootloader --location=mbr --boot-drive=vda --append="console=tty0 console=ttyS0,115200"
rootpw --lock
user --name=tester --groups=wheel --password=zynith-test --plaintext
selinux --enforcing
# boot to the login screen, as an install from the graphical installer does (a text-mode install would default to
# the console)
xconfig --startxonboot
# the live image's root file system, from the ISO the VM booted
liveimg --url=file:///run/initramfs/live/LiveOS/squashfs.img
firewall --enabled --service=mdns
poweroff
