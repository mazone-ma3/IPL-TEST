; ==============================================================================
; PC-8801 2D IPL (Track 0, Sector 1 -> $C000 ロード)
; 対応アセンブラ: z80asm / sjasmplus / pasmo 等
; ==============================================================================

LOAD_ADDR   EQU     $0000       ; 2次バイナリのロード＆実行先アドレス (変更自由)
SECTOR_CNT  EQU     $C0FE       ; mkd88 がセクタ総数を書き込む固定アドレス

            ORG     $C000

START:
            DI
            LD      SP, $C000

            ; --- メモリマップ初期化 (正規手順) ---
            ; システムワーク ($E6C2) の Port $31 バックアップ値に Bit 1 (64K RAM) を立てる
            LD      A, ($E6C2)
            OR      $02             ; Bit 1 = 1 ($0000-$7FFF をメインRAM化)
            LD      ($E6C2), A
            OUT     ($31), A

            ; テキストウィンドウ ($8000-$83FF) を $F000 へ退避してメインRAM化
            LD      A, $F0
            OUT     ($70), A

            ; --- 8255 ポートC 初期化 ---
            LD      A, $0E          ; ATN = 0
            OUT     ($FF), A
            LD      A, $0C          ; DAC = 0
            OUT     ($FF), A
            LD      A, $0A          ; RFD = 0
            OUT     ($FF), A
            LD      A, $08          ; DAV = 0
            OUT     ($FF), A

            ; --- サブシステムを両面 (2D) モードに設定 ---
            LD      A, $17          ; コマンド $17: セットサーフィスモード
            CALL    PUTCOM
            LD      A, $0F          ; 全ドライブ両面モード
            CALL    PUTDAT

            ; --- ロードループ準備 ---
            LD      HL, LOAD_ADDR   ; 転送先アドレス
            LD      BC, (SECTOR_CNT); mkd88 が埋め込んだ総セクタ数
            LD      D, 0            ; 開始トラック (0)
            LD      E, 2            ; 開始セクタ (2)

SECTOR_LOOP:
            PUSH    BC
            PUSH    DE

            ; コマンド $02: READ DATA (1セクタ, ドライブ0, トラックD, セクタE)
            LD      A, $02
            CALL    PUTCOM
            LD      A, 1            ; 1セクタ
            CALL    PUTDAT
            LD      A, 0            ; ドライブ 0
            CALL    PUTDAT
            LD      A, D            ; トラック番号 (0..79)
            CALL    PUTDAT
            LD      A, E            ; セクタ番号 (1..16)
            CALL    PUTDAT

            ; コマンド $03: SEND DATA (サブシステムから256バイト受信)
            LD      A, $03
            CALL    PUTCOM

            LD      B, 0            ; 256回ループ (B=0)
RECV_LOOP:
            CALL    GETDAT
            LD      (HL), A
            INC     HL
            DJNZ    RECV_LOOP

            ; 次のセクタ／トラックへ進める
            POP     DE
            POP     BC
            INC     E
            LD      A, E
            CP      17              ; 1トラック = 16セクタ
            JR      NZ, NEXT_SEC
            LD      E, 1            ; セクタ1へ戻す
            INC     D               ; 次のトラックへ
NEXT_SEC:
            DEC     BC
            LD      A, B
            OR      C
            JR      NZ, SECTOR_LOOP

            ; 全セクタロード完了 -> 2次バイナリへジャンプ
            JP      LOAD_ADDR

; ------------------------------------------------------------------------------
; サブシステム通信ルーチン (8255 Port $FC-$FF)
; ------------------------------------------------------------------------------
PUTCOM:
            PUSH    AF
            LD      A, $0F          ; ATN = 1
            OUT     ($FF), A
            JR      PUTDAT_BODY

PUTDAT:
            PUSH    AF
PUTDAT_BODY:
            IN      A, ($FE)
            AND     $02             ; RFD == 1 待ち
            JR      Z, PUTDAT_BODY

            LD      A, $0E          ; ATN = 0
            OUT     ($FF), A

            POP     AF
            OUT     ($FD), A        ; データ出力 (Port B)

            LD      A, $09          ; DAV = 1
            OUT     ($FF), A
WAIT_DAC1:
            IN      A, ($FE)
            AND     $04             ; DAC == 1 待ち
            JR      Z, WAIT_DAC1

            LD      A, $08          ; DAV = 0
            OUT     ($FF), A
WAIT_DAC0:
            IN      A, ($FE)
            AND     $04             ; DAC == 0 待ち
            JR      NZ, WAIT_DAC0
            RET

GETDAT:
            LD      A, $0B          ; RFD = 1
            OUT     ($FF), A
WAIT_DAV1:
            IN      A, ($FE)
            AND     $01             ; DAV == 1 待ち
            JR      Z, WAIT_DAV1

            LD      A, $0A          ; RFD = 0
            OUT     ($FF), A

            IN      A, ($FC)        ; データ入力 (Port A)
            PUSH    AF

            LD      A, $0D          ; DAC = 1
            OUT     ($FF), A
WAIT_DAV0:
            IN      A, ($FE)
            AND     $01             ; DAV == 0 待ち
            JR      NZ, WAIT_DAV0

            LD      A, $0C          ; DAC = 0
            OUT     ($FF), A

            POP     AF
            RET
