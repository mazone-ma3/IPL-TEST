C:/WINAP/mc6809-toolchain-1.1.0-rc3-windows-x86_64/bin/mc6809-clang -c -o ipl.o ipl.s
C:/WINAP/mc6809-toolchain-1.1.0-rc3-windows-x86_64/bin/mc6809-ld   --image-base=0 -Ttext=0x100 -o ipl.elf ipl.o
C:/WINAP/mc6809-toolchain-1.1.0-rc3-windows-x86_64/bin/llvm-objcopy -I elf -O binary ipl.elf ipl.bin
mkd77 ipl.bin %1 ds1.d77
