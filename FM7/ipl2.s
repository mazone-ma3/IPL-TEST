;====================================================================
; FM-77AV / 2DD Direct FDC Boot Sector Loader (256 bytes max)
; Load Address: $0100
;====================================================================

            .EQU        FDC_CMD,$FD18           ; W: Command / R: Status
            .EQU        FDC_TRK,$FD19           ; Track Register
            .EQU        FDC_SEC,$FD1A           ; Sector Register
            .EQU        FDC_DAT,$FD1B           ; Data Register
            .EQU        FDC_SIDE,$FD1C          ; Side Select (bit0)
            .EQU        FDC_DRV,$FD1D           ; Drive Select & Motor (bit7=Motor)
            .EQU        FDC_MODE,$FD1E          ; 2DD Mode (bit6: 0=2DD 1STEP, 1=2D 2STEP)
            .EQU        FDC_FLG,$FD1F           ; bit7=DRQ, bit6=IRQ

            .EQU        DEST,$300               ; 本体の展開先開始アドレス

            .EQU        SECTOR,256
            .EQU        SIZE,30000
            .EQU        SECTORS, (SIZE+SECTOR-1)/SECTOR  ; 読み込むセクタ数

;           .EQU        SECTORS,320             ; 読み込む総セクタ数 (例: 320セクタ = 80KB)

;            ORG     $0100

            .globl  _start

_start:
START:
            ORCC    #$50            ; IRQ / FIRQ 割り込み禁止
            LDS     #$07FFF          ; スタックポインタ初期化

            lda     #0x3b
            sta     0x0     ; break key cancel
            ldd     #0x0
            std     0xfff6

            LDU     #0x7F00
            lda     #1
            sta     0xfd13  ;サブモニタROMをAに


            CLRA
            TFR     A,DP            ; DP = $00 に固定 (Directページ高速化)
;            SETDP   $00

            ; 1. FDDモーターON & ドライブ0選択
            LDA     #$80            ; bit7=1 (Motor ON), Drive 0
            STA     FDC_DRV

            ; 2. 2DDモード（1STEP）へ切り替え
            LDA     FDC_MODE
            ANDA    #$BF            ; bit6 = 0 (1STEP / 2DDモード有効化)
            STA     FDC_MODE

            ; 3. FDCをTrack 0へリストア (Restore Command: $00)
            CLR     FDC_TRK
            LDA     #$00            ; Restore, 6ms step rate
            BSR     EXEC_CMD_WAIT

            ; 読み込みパラメータ初期化
            LDX     #DEST           ; X = メモリ書き込みポインタ
            LDU     #SECTORS        ; U = 残り読み込みセクタ数 (16bit)
            CLR     CUR_TRK        ; 現在のトラック (0..79)
            CLR     CUR_SIDE       ; 現在のサイド (0..1)
            LDA     #2              ; Track 0, Side 0, Sector 2 から開始
            STA     CUR_SEC

LOAD_LOOP:
            ; --- サイド設定 ---
            LDA     CUR_SIDE
            STA     FDC_SIDE

            ; --- トラック不一致ならシーク実行 ---
            LDA     CUR_TRK
            CMPA    FDC_TRK
            BEQ     DO_READ

            STA     FDC_DAT        ; 目標トラック番号をデータレジスタへ
            LDA     #$10            ; Seek Command ($10)
            BSR     EXEC_CMD_WAIT

DO_READ:
            ; --- セクタ番号設定 & Read Sectorコマンド発行 ---
            LDA     CUR_SEC
            STA     FDC_SEC
            LDA     #$80            ; Read Single Sector ($80)
            STA     FDC_CMD

            ; --- 256バイトのデータ転送ループ (DRQ / IRQ ポーリング) ---
            CLRB                    ; B = 256回ループカウンタ (0 -> 256)
READ_BYTE:
            LDA     FDC_FLG        ; bit7=DRQ, bit6=IRQ
            BMI     GET_DATA        ; DRQ=1 ならデータ取得へ
            BITA    #$40            ; IRQ=1 (コマンド終了/エラー中断) チェック
            BEQ     READ_BYTE       ; まだなら待機
            BRA     CHECK_STAT      ; 早期終了時はステータス確認へ

GET_DATA:
            LDA     FDC_DAT        ; FDCから1バイト読み出し
            STA     ,X+             ; メモリへ格納してポインタ更新
            DECB
            BNE     READ_BYTE

            ; --- IRQ=1 (セクタ読み込み完了) まで待機 ---
WAIT_IRQ:
            LDA     FDC_FLG
            BITA    #$40
            BEQ     WAIT_IRQ

CHECK_STAT:
            LDA     FDC_CMD        ; ステータス読み出し (IRQクリア)
            BITA    #$1C            ; bit4(RNF), bit3(CRC), bit2(Lost Data)
            BNE     BOOT_ERR        ; いずれかが1ならエラー停止

            ; --- 次のセクタ / サイド / トラックへ更新 ---
            INC     CUR_SEC
            LDA     CUR_SEC
            CMPA    #17             ; セクタ1?16まで
            BLO     NEXT_CNT

            LDA     #1              ; セクタを1に戻す
            STA     CUR_SEC
            INC     CUR_SIDE       ; サイド反転 (0 -> 1)
            LDA     CUR_SIDE
            CMPA    #2
            BLO     NEXT_CNT

            CLR     CUR_SIDE       ; サイドを0に戻す
            INC     CUR_TRK        ; シリンダ番号 +1 (0..79)

NEXT_CNT:
            LEAU    -1,U            ; 残りセクタ数 -1
            CMPU    #0
            BNE     LOAD_LOOP

            ; ロード完了：本体へジャンプ
            JMP     DEST

BOOT_ERR:
            ; エラー時は無限ループ
            BRA     BOOT_ERR

;--------------------------------------------------------------------
; FDCコマンド発行＆IRQ完了待ちサブルーチン
;--------------------------------------------------------------------
EXEC_CMD_WAIT:
            STA     FDC_CMD
            LDB     #16             ; コマンド受付直後のBusy反映待ちディレイ
DLY_LOOP:   DECB
            BNE     DLY_LOOP
WAIT_DONE:
            LDA     FDC_FLG
            BITA    #$40            ; bit6 = IRQ
            BEQ     WAIT_DONE
            LDA     FDC_CMD        ; ステータス空読みでIRQクリア
            RTS

;--------------------------------------------------------------------
; ワーク変数 (DP=$00 内なのでダイレクトアドレッシング可能)
;--------------------------------------------------------------------
CUR_TRK:    .BYTE     0
CUR_SIDE:   .BYTE     0
CUR_SEC:    .BYTE     0

;--------------------------------------------------------------------
; 256バイト境界までゼロ埋め ($0100?$01FF)
;--------------------------------------------------------------------
;            FILL    $00, $0200-*
;            END     START
