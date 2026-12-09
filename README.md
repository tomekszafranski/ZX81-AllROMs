# ZX81-AllROMs

## Why?
Let's assume, you are Sinclair's retro computers fan. As such, you probably have on your shelf, not only glorious [ZX Spectrum](https://en.wikipedia.org/wiki/ZX_Spectrum) but also its predecessor [ZX81](https://www.timexsinclair.com/computers/sinclair-zx81/index.html) (Timex 1000 in US), which had really limited capabilities (1KB/2KB of RAM, no color, no sound and poor flat keyboard) but with 1.5 million units sold, also has its place in computer history. As you hopefully keep it in a working condition, it would be nice - from time to time - to run a program or play a game. 

If you are a real fan you would probably load them from original tapes (assuming you have wide collection). A bit simpler solution would be to use modern [Maxduino](https://lotharek.pl/productdetail.php?id=409) device that allows to load programs in a old fashion style (long) but from SD card instead of tape - this would also be the case for new games. On the other hand, if you do really "serious stuff" you probably already have the more convenient solution like [ZXpand](https://www.tindie.com/products/easypcb/zxpand-zx81-timex-1000-sd-card-interface-zxpand/) (storage, sound and joystick in one). However, for most of users, the simplest solution would be to connect a device that lets you choose from collection of best programs and games that you can run in no time (as a matter of fact, there was a cartridge solution [TS 1510](https://www.timexsinclair.com/product/ts-1510-cartridge-player/index.html) but there were only four cartridges released).

The goal of this project was to build a device that can be easily connected to any ZX81, has a 16KB RAM (in case you don't have one or can't connect another extension) and allows to instantly load one of 100+ favorite program/games. 

I have found similar device on eBay but it has certain disadvantages: it's much bigger in size then needed, utilizes SPI EEPROMs which require Z80 PIO chip and loads slowly, is limited to 16 games and what's most important - it is not open sourced. So I have decided to build my own and share it with you.

To build such a device couple of things have to be designed/problems have to be solved: 
* EPROM chip big enough to fit many games
* access "huge" EPROM memory in tiny address space
* load a program into RAM and run it
* prepare menu program that autoruns after reset
* add external 16KB RAM
* make it as small and compact as possible (less ICs in general).

Attention: I admit I had challenges in this project that I could not resolve for some time due to limited resources and - unfortunately - errors, misunderstandings and lack of knowledge in certain github repositories. AI couldn't help either due to limited knowledge. That is why I've decided to describe/discuss design in more details.

## Design

### Storing things

There are two options for DIP memory chips: 
* UV EPROMs 27C800 and 27C160 which have huge capacity - 1 or 2 MB (assuming average program is 10KB - 100-200 of them will fit). the problem is they are 42-pins ICs with require special socket and special programming adapter
* Flash EEPROMs 39SFS010/020/040 with smaller 128/256/512 KB capacity (approx. 10-50 programs) but 32-pin package and easily programmable.

### Autorunning custom ROM

You could always run the code from attached ROM using RAND USR 8192 but it might start itself as well. Most widely known solution designed by [Wilf Rigter](https://quix.us/timex/rigter/AutoBasic.html) involves modifying original ZX81 ROM, so that (if shift key is not pressed) custom code at 2000h is run automatically on boot (see example in [ZX81 External EEPROM Builder](https://github.com/general-ackbar/ZX81-external-eprom-builder)). It replaces RAM check routine to add code to check the key and act accordingly and to distinguish between RESET and NEW. However as mentioned before, you have to modify your ROM. On the other hand, this code doesn't do much except of executing the initialization that was skipped due to squeezing additional code. 

It seems, that more elegant and non-invasive way would be to let the system initialize on its own and take control when it is done - instead of running Basic, jump to your own code. INITIALISATION routine that is executed after RAM-CHECK routine is located at 03E5h-0418h (see [ZX81 ROM Disassembly](https://k1.spdns.de/Vintage/Sinclair/80/Sinclair%20ZX81/ROMs/zx81%20version%202%20%27improved%27%20rom%20disassembly%20%28Logan%2C%20O%27Hara%29.html) for details). To get it done, we need to take over control when processor wants to read selected location in above area and supply jump-to-our-code command. Detection can be done in hardware using decoders/comparators or in software using GAL (often seen in computers of the era). GAL is programmed to detect memory read for selected address in initialization area, disables original ROM, activates custom ROM that supplies changed bytes making finally required jump.

Decoding done by GAL in this case is not full (not enough inputs) - only upper 12 bits of address are checked, so we have to supply more bytes. The best hook-up would be the end of initialization routine - 041xh, however this area includes CALL CLEAR and CALL CURSOR-IN that depend on ROM version and are called from other places as well, so to make it version-and-crash-proof we supply 16 bytes within 040xh area with last instruction being changed to JP 2000h (see beginning of included assembler code for details).

### Runing P-files

If you started your code using modified ROM or method similar to original cartridges you have at least some initialization to do before you could run program copied from ROM. However, if you let your machine initialize itself as it normally does all you need is to mimic the behavior of LOAD "" to run it. You can see in emulator (e.g. [EightyOne](https://sourceforge.net/projects/eightyone-sinclair-emulator/)) that newer games usually starts automatically but older/smaller games sometimes do not. If you encounter such program you have to identify what is needed - simple RUN (the case when the program was saved from command line) or RUN line_number (the case when the program has SAVE line and should be run line with RAND USER addr). You can supply this number when building your ROM it will be used if program does not have autostart enabled.
Even if you don't feel like modifying ROM you could use similar method, used by original TIMEX 1510 cartridges (see details of p2TS1510 utility in [zx-81 utils project](https://github.com/ryangray/zx81-utils#p2ts1510)). The complication in both cases is the fact that control is passed to cartridge almost immediately after boot so system setup (of not easily defined scope) is left to you. 
## Remarks

For all of this to make sense you need 16KB of RAM. If not detected will stop.

Have fun!

Tomek

> [!NOTE]
> **Disclaimer**: This is my project that I’ve built and it works for me. You can do it as well but remember, you’re responsible for your own doings and the consequences, not me.
>
> **Licensed under**: CERN Open Hardware Licence Version 2 - Strongly Reciprocal. Read [CERN-OHL-S](https://ohwr.org/cern_ohl_s_v2.txt)
