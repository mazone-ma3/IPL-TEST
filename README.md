# IPL TEST
IPL起動実験 読み物 By m@3

タイトルの通り、自作IPLでディスク(またはROM)起動する実験です。

実践してみた完全版のソースはPRJ_DS1の方にあります。

This software includes code generated with the assistance of [Gemini & Grok], an AI developed by [Google & xAI].

要dd

・X68000版

elf2x68kで生成してください。

・MSX版

z88dkで生成してください。

・PC-98版

OpenWatcomで生成してください。

以下、2026/12/18追加(Google AI検索と作成) 付属の.cをgcc等でコンパイルしておいてください。PC-88/X1版はテスト用プログラムの代わりにz88dkの0番地開始のバイナリも使えます。各.cの使い方はヘルプを参照してください。

・PC-88版

二段構えIPL。ipl.asmまたはfastipl.asmとtest_main.asmをアセンブル後、make_2d.exeでバイナリを指定して.d88を作成

・X1版

IPLのロード機能を使います。test_x1.asmをアセンブル後、z88toxld882.exeでバイナリを指定して.d88を作成

・FM-7/77AV版

llvm-mc6809を使用してmake.bat(2D用、BIOS使用)、make2.bat(2DD用、FDC直接操作)で.d77を作成します。バイナリは300番地開始で用意してください。.batは環境に応じて修正してください。


