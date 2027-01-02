z# ZX81-AllROMs

## Why?
Let's assume, you are Sinclair's retro computers fan. As such, you probably have on your shelf, not only glorious [ZX Spectrum](https://en.wikipedia.org/wiki/ZX_Spectrum) but also its predecessor [ZX81](https://www.timexsinclair.com/computers/sinclair-zx81/index.html) (Timex Sinclair 1000 or [TS 1000](https://www.timexsinclair.com/computers/timex-sinclair-1000/index.html) in US), which had really limited capabilities (1KB/2KB of RAM, no colour, no sound and poor membrane keyboard) but with 1.5 million units sold, has its place in computer history as well. As you hopefully keep it in working condition, it would be nice, from time to time, to run a program or play a game. 

If you are a real fan, you would probably load it from original tape (assuming you have wide collection). A bit simpler solution would be to use modern [Maxduino](https://lotharek.pl/productdetail.php?id=409) device that allows to load programs in a old fashion way (long) but from SD card instead of tape (this might also be the case for new games). On the other hand, if you do "serious stuff" you probably already have the more convenient but difficult to get solution like [ZXpand](https://www.tindie.com/products/easypcb/zxpand-zx81-timex-1000-sd-card-interface-zxpand/) (storage, sound and joystick in one). However, for most of users, the simplest approach would be to connect a device that lets you choose from collection of best programs and games and quickly run selected one. As a matter of fact, there was a cartridge solution [TS 1510](https://www.timexsinclair.com/product/ts-1510-cartridge-player/index.html) for [TS 1500](https://www.timexsinclair.com/computers/timex-sinclair-1500/index.html) computer (late version of TS 1000) but only four cartridges were released.

The goal of this project was to build a device that could be easily connected to ZX81, has a RAM extension (in case you don't have one or can't connect another module) and allows to instantly load one of your favourite programs stored in EPROM. 

_Note: I admit I had challenges with this project that I could not resolve for some time due to limited resources available on a subject and - unfortunately - generally low quality of some github repositories (e.g. PCBs that have never been assembled or code that has never been run). That is why I've decided to discuss design and solution in more details._

## 1. Design

Generally speaking, to build such a dream device, couple of things have to be designed/problems have to be solved: 
* Choose EPROM chip to store programs. Chip should be in DIP package so that, not only it's period correct but can be easily reprogrammed by user. EPROM size should be big enough to store whole collection of games - 100 would make sense to me.
* We need a mechanism to access that "huge" EPROM capacity within ZX81 tiny address space.
* We will have many programs so a menu system is needed to choose required one. It would be nice if menu show up automatically after powering up. We also need to store its code somewhere.
* After selecting a program, it should be copied to RAM and started automatically. Loading programs should be quick - 1-2 seconds would be OK for me.
* It is assumed that user builds his/her own program compilations so we might need a kind of automation to make it simpler.
* There should be 16KB (or more) of RAM onboard.
* Finally, as Steve Wozniak liked it - as few chips as possible :-) 

### Storing programs

Following EPROM chips in DIP package have been tested:
* 28-pin EEPROM W27C512 - this is only 64KB, but might be good for start or for testing as it is commonly available
* 32-pin EEPROMs W27C010/W27C020/W27E040 - same as above but 128/256/512 KB
* 32-pin FLASH memory 29F010/29F020/29F040 or 39SF010/39SF020/39SF040 - 128/256/512 KB
* 42-pin UV EPROMs 27C800/27C160, which have biggest capacity - 1/2 MB, but require special [programming adapter](https://ccomodore64.blogspot.com/2020/06/programowanie-pamieci-m27c800-i.html) and UV eraser if you want to change content.

To access EPROM content (programs but also menu code) we use 8KB custom ROM address space 2000h-3FFFh. This space is divided into two areas: 4KB for code and 4KB for data. Access to big EPROM memory in small data space is possible thanks to banking mechanism: EPROM's lines A0...A11 are connected directly to address bus and lines A12...A19 comes from bank register 74LS574. Register stores 8-bit bank number that selects 1 of 256, 4KB banks (maximum capacity 1MB). This register has tri-states outputs that allows to switch off banking (outputs are pulled down by resistors, so disabling means in fact that bank 0 is active). Bank 0 contains code, bank 1 contains program directory and banks 2-255 contain programs. 27C160 is 2MB chip and is accessible as two independent 1MB parts selected by jumper. Memory map looks as follows:

| **Address range** | **Content** |
| :--- | :--- |
| 0000h-1FFFh | original 8KB ROM |
| 2000h-2FFFh | Decoding logic disables banking mechanism (register outputs in high impedance state) so this corresponds to first 4KB of EPROM. As a matter of fact, as code uses only 1.5KB, the only area that is active is 2200-27FFh. Remaining 2.5KB is not decoded nor used, potentially to be used by others |
| 3000h-3FFFh | 4KB data space window (which 4KB of EPROM data is visible through the window is determined by bank number). To change bank, write to IO port 7Fh. |
| 4000h-BFFFh | onboard 32KB of RAM (original RAM is disabled) |
| C000h_FFFFh | mirror of first 16KB of RAM (needed for ZX81 curious display system to work) |

### Program directory

Program directory consists of 28-bytes entries that describe programs included into compilation. Maximum number of programs is 144 (9 menu pages x 16 programs). Directory is built automatically by python tool described later. Anatomy of the entry is shown below.
| **Byte number** | **Meaning** |
| :---  | :--- |
| 0     | '#' marks valid directory entry |
| 1-18  | Program name filled with spaces (ASCII) |
| 19-20 | KB (8..1023) where program starts, later recalculated into required bank number. Program's start is aligned to full KB and filled up with FFh to full KB. Program don't have to start from beginning of bank, which minimize wasted memory. |
| 21    | Program size in KB (for menu) |
| 22-23 | Program size in bytes (limited to 16KB in python tool) |
| 24-25 | Autostart line number or zero if feature is not used |
| 26-27 | not used (FFh) |

### Autorunning custom ROM

You could run code from attached EPROM using RAND USR 8192 but it would be more convenient if it starts automatically. Most widely known solution is the one proposed by Wilf Rigter that involves modifying ZX81 ROM v2, so that (if Shift key is not pressed) custom code at 2000h is run automatically on boot (study [original article](https://quix.us/timex/rigter/AutoBasic.html) and then have a look at _asm/zx81_modified.asm_ (ROM code) in [ZX81 External EEPROM Builder](https://github.com/general-ackbar/ZX81-external-eprom-builder) repository). It replaces RAM check routine with custom code to check the Shift key status and act accordingly and to distinguish between RESET and NEW (no autorun in this case). Downside of the this solution is the fact you have to modify your ROM - not easy in original machine also you may have different version. On the other hand, as far as autorun feature is concern, the code doesn't do much except executing the initialization that had to be skipped in first place due to squeezing additional code. 

It seems, that more elegant and non-invasive way would be to let the system initialize on its own and take control when it is done - instead of running BASIC, jump to your own code. INITIALISATION routine that is executed after RAM-CHECK routine is located at 03E5h-0418h (see page 6 in [ZX81 ROM Disassembly](https://archive.org/details/complete-timex-ts1000-sinclair-zx81-rom-disassembly) for details). To get it done this way, we need to take over control when processor wants to read selected locations in above range and sneak in jump-to-our-code command. Detection can be done in hardware using decoders/comparators or more on software side - using GAL (often seen in computers of that era). GAL's logic detects memory read for selected addresses in initialization area, disables original ROM, activates custom ROM that supplies changed bytes allowing to make required jump.

Assuming, we want to throw in long jump instruction we need to intercept at least couple of bytes. Decoding done by GAL takes into account upper 12 bits of address, so we have to supply 16 bytes block. The best hook-up area would be the end of initialization routine - 041xh, however this area includes calls to CLEAR and CURSOR-IN routines that depend on ROM version and are called from other places as well. To make it version-and-crash-proof we aim for 040xh range instead, where last instruction is changed to _JP CustomCode_ (see included assembler code for details).

### Loading and starting P-files

ZX81 programs and games come in form of P-files which are really dumps of computer memory, including most of system variables, Basic program and screen content. To run it, we should first copy it into memory, starting from place that it was dumped from, which is always 4009h. Reasonable and tempting idea would be to implement solution similar to mentioned earlier cartridge games released for TIMEX 1510 that behaved exactly this way (see details of p2ts1510 utility in [zx-81 utils project](https://github.com/ryangray/zx81-utils#p2ts1510) for generic cartridge codes _*.a80_ programs). We should however, have two things in mind: (1) cartridges were run (on Timex 1500) immediately after boot, so apart from copying bytes, most of code is initialization, which in our case will be already done, (2) we will copy P-file which overwrites most of memory (including screen), the only area that remains untouched is first 9 bytes of system variables (4000h-4008h). After proper system initialization, this is the only place that needs to be set up before running program (see example _loader.asm_ in [ZX81 External EEPROM Builder](https://github.com/general-ackbar/ZX81-external-eprom-builder) repository). 

Most of modern games have embedded address of next line to be executed in NXTLIN system variable (4029h) and will autostart if we jump into NEXT-LINE routine (0676h) at the end of our code. But some, especially older Basic programs, will not start automatically and needs to be started manually by issuing _RUN_ or _RUN line_number_ (one reason for this being the fact that SAVE was often a part of the code and should be omitted in normal run). In such cases, identified _line_number_ is turned into line address using LINE-ADDR routine (09D8h) and put into NXTLIN variable before transitioning to BASIC. This will spare us from manually starting or modifying P-file. 

Program is copied into RAM using LDIR command, which is executed couple of times for subsequent banks. Copying time for 16KB program is 0.11 seconds.

### NEW vs Reset 

If you simply run games, probably system behavior after NEW command (when you quit to Basic) does not matter a lot to you, but if you think about it - menu shouldn't be shown. Unfortunately, the only distinction (without modifying ROM according to Wilf Rigter's receipe)  between NEW command and start/reset condition is being in NEW-COMMAND routine (at 03CBh) itself. So to fix it, we have to add mechanism similar to described earlier autorun - detect memory read in 03Cxh area and substitute original bytes with our code that has one thing to do - set marker for NEW. It turns out, that DE registers are not used through all initialization, so we set them to possibly unique value, which is checked at the end of initialization to decide, if custom program (menu) should be run.

As a tribute to Will Rigter and his [AUTOBASIC](https://quix.us/timex/rigter/AutoBasic.html) code, I've also added checking Shift key at start. If pressed during startup or reset, menu is skipped and Basic is run.

### 32 KB of RAM and WRX

Board features 32KB of RAM, based on [ZX81 External RAM](https://github.com/zxinfo-diy-electronics/zx81-external-ram) project (with some modifications) and Wilf Rigter's article [32KB SRAM for the ZX81](https://www.timexsinclair.com/article/32k-sram-for-the-zx81/index.html). 32KB RAM is mostly needed for programs that use High Resolution Graphics (HRG) mechanism, WRX being the most popular one. Additional 16KB appears in 8000h-BFFFh region, resulting in continuous 32KB from 4000h. Explicit setting 32KB is not needed for running games, so if you want it in Basic, issue NEW command after quit.

As you may noticed on the schematic, logic: /RAM_OE = /RD + /RFSH that is needed for WRX (additional data is read during refresh cycle) is implemented with diodes and not in GAL, simply because there were no more available pins. It's more reasonable then adding another GAL or even logic IC just for this one operation. There is additional resistor on RAM /WE pin to ensure that it doesn't fall low during switching by CPU, what would corrupt the picture. Also, a capacitor on RAM /CS line is added to introduce some delay, for the same reason (here, I really had artifacts). According to shared knowledge, the best tool for testing WRX/HRG is [MaxDemo](https://bodo4all.fortunecity.ws/zx/maxdemo.html) by Bodo Wenzel.

Unfortunately, this is theory. I reality, making WRX work is much more difficult because it totally depends on a machine - something that works for one setup might not work for another. E.g. after installing mentioned above capacitor, I've noticed that artifacts appeared again. After empirical investigation (touching pins with your finger, which has capacity to ground) - I've added 33pF capacitor to D1 (??) :-) Works great, but only for this machine. Good news is, it matters only for programs that require WRX, no issues when running everything else.

## 2. Assembly

KiCad design for PCB v5 is shown below.

<img width="842" height="1070" alt="ZX81AllROMs_board" src="https://github.com/user-attachments/assets/740d6dc1-3b27-4249-adbe-8dfa571ee7a7" />

and assembled version:

<img width="842" height="1064" alt="ZX81-AllROMs_photo" src="https://github.com/user-attachments/assets/891e4a9a-e9ef-4b7c-af60-706473311c60" />

You should use sockets at least for EPROM (change for another one) and GAL (reprogramming). For EPROM you may actually use goldpin precision sockets to be able to fit different ICs. Board is mounted vertically, solder side to user.

| **Jumper** | **Usage** |
| :--- | :--- |
| "27C160" on component side | Optional. The bigest 2MB chip is accessed as two independent 1MB compilations. This jumper (or you may install a switch) selects with part is active |
| "32/42pin vs 28pin" solder jumper | Required. This is just in case you want to experiment with small W27C512 chip, for all other cases, solder 32/42pin side |
| "Disable ZX81 RAM" solder jumper | Required. This disables ZX81 RAM (/RAMCS line to +5V) and should be closed except for rare cases when you don't use onboard RAM |

If you do not care for WRX - you may not install R1, C7 and D3.

Before you can use it, you have to program your EPROM and GAL. For EPROM - first build your compilation with supplied tool, for GAL - choose GAL22V10 and load *.JED file, both using standard programmer. If you want to change GAL program (should not be needed), you have to compile *.PLD file using [WINCUPL 5.x](https://www.microchip.com/en-us/development-tool/wincupl) tool (yes, this is particularly disturbing old tool that will make you cry).

## 3. Usage

### Selecting program

After automated start (it takes about 2 seconds to test 16KB of memory), menu screen is displayed. Navigation using keys listed at the bottom.

<img width="1920" height="1377" alt="screen2" src="https://github.com/user-attachments/assets/95225902-d552-4d26-95b7-cf1be453e603" />

### Preparing EPROM content

**It is possible and absolutely recommended to prepare own compilations of favourite program/games**. All you need is set of *.p files and a EPROM programmer. Preparing EPROM content requires merging code, dynamically built program directory and all programs into one file. There is a python script to automate whole process (you need [Python](https://www.python.org/downloads/) installed).

``python buildallroms.py programs_list_file rom_size``

* _programs_list_file_ is list of programs to include into compilation (one program per line). Programs should be in *.p format and located in PROGRAMS sub-directory. Names on the list should correspond to filenames without extension. If semicolon is the first character in line, line is not processed. To add autostart line number for a program, add it after program name, separated by comma. See example below.

```
Against Elements
;Boulder Logic
Cosmic Payback
Manic Miner
3D Monster Maze,1
Forty Niner
Mazogs
Rocket Man
Sea War
The Gauntlet,1
ZX-Galaxians,20
```

* _rom_size_ is EPROM size in KB (used to check whether programs fit)

Script also search for _code.bin_ file (compiled startup/menu code) and creates result _allroms.bin_ file for burning into EPROM. 
Asterisk after program's size indicates that autostart lines has been set for it.

<img width="734" height="459" alt="commandline" src="https://github.com/user-attachments/assets/54ea48c0-e5b4-49f7-b3b7-5942cd4a787d" />

## 4. Remarks

* Menu program will not run if less then 16KB RAM is detected.

* If you have problems running required program, try it in emulator first (e.g. [EightyOne](https://sourceforge.net/projects/eightyone-sinclair-emulator/)). There you can check if it runs at all, if it autostarts, which line should it be started from or which features (32KB RAM, WRX) are required.

* PCB v4 is designed for 16KB RAM and PCB v5 is designed for 32KB RAM, but even without RAM they are not compatible because assignment of GAL's outputs is changed.

* Z80 code was compiled using fast [RASM Assembler](https://github.com/EdouardBERGE/rasm) - download it [here](https://github.com/EdouardBERGE/rasm/releases)

## 5. Credits

* Design of user interface was inspired by similar solution by Miroslav Cina, who has also performed extensive tests. Thank you!

* 32KB RAM WRX is based on [zx81-external-ram](https://github.com/zxinfo-diy-electronics/zx81-external-ram) project by Thomas Heckmann. Great work!

* Will Rigter's AUTOBASIC code was a benchmark for autorun feature also, he is a man behind WRX. See full list of his articles on [timexsinclair.com](https://www.timexsinclair.com/indiv/wilf-rigter/index.html).

Have fun!

Tomek

> [!NOTE]
> **Disclaimer**: This is my project that I’ve built and it works for me. You can do it as well but remember, you’re responsible for your own doings and the consequences, not me.
>
> **Licensed under**: CERN Open Hardware Licence Version 2 - Strongly Reciprocal. Read [CERN-OHL-S](https://ohwr.org/cern_ohl_s_v2.txt)
