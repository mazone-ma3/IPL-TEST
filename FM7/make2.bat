C:/WINAP/mc6809-toolchain-1.1.0-rc3-windows-x86_64/bin/mc6809-clang -c -o ipl2.o ipl2.s
C:/WINAP/mc6809-toolchain-1.1.0-rc3-windows-x86_64/bin/mc6809-ld   --image-base=0 -Ttext=0x100 -o ipl2.elf ipl2.o
C:/WINAP/mc6809-toolchain-1.1.0-rc3-windows-x86_64/bin/llvm-objcopy -I elf -O binary ipl2.elf ipl2.bin
mkd77_2 -2dd ipl2.bin %1 ds12dd.d77
