            ORG     $0000

;			DS 32

            LD      HL, MSG
            LD      BC, $2000       ; アトリビュートVRAM 左上
            LD      DE, $3000       ; テキストVRAM 左上
            LD      A, 12           ; 文字数
LOOP:
            PUSH    AF
            LD      A, $07          ; 文字色: 白 (GRB = 111)
            OUT     (C), A
            INC     BC

            LD      A, (HL)         ; 1文字取得
            INC     HL
            PUSH    BC
            LD      B, D
            LD      C, E
            OUT     (C), A          ; テキストVRAMへ書き込み
            INC     DE
            POP     BC

            POP     AF
            DEC     A
            JR      NZ, LOOP

HALT_LOOP:
            HALT
            JR      HALT_LOOP

MSG:        DB      "X1 BOOT OK!!"
