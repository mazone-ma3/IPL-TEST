            ORG     $0000

            LD      HL, MSG
            LD      DE, $F3C8       ; テキストVRAM 左上
            LD      BC, 15
            LDIR
HALT_LOOP:
            HALT
            JR      HALT_LOOP

MSG:        DB      "64K RAM BOOT OK"
