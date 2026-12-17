; ==============================================================================
; PC-8801 2D 高速IPL (トラック一括READ + コマンド$12 2バイト高速転送 修正版)
; ==============================================================================

LOAD_ADDR   EQU     $0000       ; 2次バイナリのロード＆実行先アドレス
SECTOR_CNT  EQU     $C0FE       ; mkd88 がセクタ総数を書き込む固定アドレス

            ORG     $C000

START:
            DI
            LD      SP, $C000

            ; --- メモリマップ初期化 ---
            LD      A, ($E6C2)
            OR      $02             ; Bit 1 = 1 ($0000-$7FFF をメインRAM化)
            LD      ($E6C2), A
            OUT     ($31), A

            LD      A, $F0          ; テキストウィンドウ ($8000-$83FF) を $F000 へ退避
            OUT     ($70), A

            ; --- 8255 ポートC 初期化 (ATN=0, DAC=0, RFD=0, DAV=0) ---
            LD      A, $0E
            OUT     ($FF), A
            LD      A, $0C
            OUT     ($FF), A
            LD      A, $0A
            OUT     ($FF), A
            LD      A, $08
            OUT     ($FF), A

            ; --- サブシステムを両面 (2D) モードに設定 ---
            LD      A, $17          ; コマンド $17: セットサーフィスモード
            CALL    PUTCOM
            LD      A, $0F          ; 全ドライブ両面モード
            CALL    PUTDAT

            ; --- ロードループ準備 ---
            LD      HL, LOAD_ADDR   ; 転送先アドレス
            LD      BC, (SECTOR_CNT); 残り総セクタ数 (1..1279)
            LD      D, 0            ; 現在のトラック番号 (0..79)
            LD      E, 2            ; 開始セクタ番号 (トラック0はセクタ2から)

TRACK_LOOP:
            ; このトラックで読み込むセクタ数 (A) を計算 (17 - E)
            LD      A, 17
            SUB     E

            ; 残り総セクタ数 (BC) が A 未満なら C に制限
            INC     B
            DEC     B
            JR      NZ, DO_READ
            CP      C
            JR      C, DO_READ
            LD      A, C

DO_READ:
            PUSH    BC              ; 残り総セクタ数退避
            PUSH    DE              ; D=トラック, E=開始セクタ退避
            PUSH    AF              ; A=今回読むセクタ数退避

            ; コマンド $02: READ DATA (1トラック分一括読み込み)
            LD      B, A            ; B = セクタ数
            LD      A, $02
            CALL    PUTCOM
            LD      A, B            ; セクタ数 (1..16)
            CALL    PUTDAT
            XOR     A               ; ドライブ 0
            CALL    PUTDAT
            LD      A, D            ; トラック番号
            CALL    PUTDAT
            LD      A, E            ; 開始セクタ番号
            CALL    PUTDAT

            ; コマンド $12: FAST SEND DATA (高速2バイト転送)
            LD      A, $12
            CALL    PUTCOM

FAST_SEC_LOOP:
            PUSH    BC              ; 外側セクタカウンタ退避
            LD      B, 128          ; 128ペア = 256バイト

FAST_PAIR_LOOP:
            ; ★重要: 2バイト(1ペア)ごとに RFD = 1 を立てて次のペアを要求する
            LD      A, $0B          ; RFD = 1
            OUT     ($FF), A

            ; 1バイト目待ち (DAV == 1)
WAIT_DAV_HI:
            IN      A, ($FE)
            AND     $01
            JR      Z, WAIT_DAV_HI

            LD      A, $0A          ; RFD = 0
            OUT     ($FF), A

            IN      A, ($FC)        ; 1バイト目取得
            LD      (HL), A
            INC     HL

            LD      A, $0D          ; DAC = 1
            OUT     ($FF), A

            ; 2バイト目待ち (DAV == 0)
WAIT_DAV_LO:
            IN      A, ($FE)
            AND     $01
            JR      NZ, WAIT_DAV_LO

            IN      A, ($FC)        ; 2バイト目取得
            LD      (HL), A
            INC     HL

            LD      A, $0C          ; DAC = 0
            OUT     ($FF), A

            DJNZ    FAST_PAIR_LOOP

            POP     BC              ; 外側セクタカウンタ復帰
            DJNZ    FAST_SEC_LOOP

            ; --- 残りセクタ数とトラック番号の更新 ---
            POP     AF              ; A = 今回読んだセクタ数
            POP     DE              ; D = 現在のトラック番号
            POP     BC              ; BC = 残り総セクタ数

            ; BC = BC - A
            LD      E, A
            LD      A, C
            SUB     E
            LD      C, A
            JR      NC, NO_BORROW
            DEC     B
NO_BORROW:
            ; 次のトラック準備 (トラック番号 +1, 開始セクタは常に 1)
            INC     D
            LD      E, 1

            ; BC != 0 なら次のトラックへ
            LD      A, B
            OR      C
            JR      NZ, TRACK_LOOP

            ; 全セクタロード完了 -> 実行開始
            JP      LOAD_ADDR

; ------------------------------------------------------------------------------
; サブシステム通信ルーチン (コマンド/パラメータ送信用)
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
            OUT     ($FD), A        ; データ出力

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
