# ZX81-AllROMs

## Why?
Let's assume, you are Sinclair retro computers fan. As such, you probably have on your shelves, not only glorious [ZX Spectrum](https://en.wikipedia.org/wiki/ZX_Spectrum) machine but also its predecessor [ZX81](https://www.timexsinclair.com/computers/sinclair-zx81/index.html), which had very limited capabilities (1KB of RAM, no color, no sound and flat keyboard) but also has its place in computer history with 1.5 million units sold. As it's hopefully in a working condition, it would be nice - from time to time - to run a program or play a game. 

If you are a real fan you would probably load it from original tape (assuming you have wide collection). A bit simpler solution would be to use modern [Maxduino](https://lotharek.pl/productdetail.php?id=409) device that allows to load programs in a old fashion style (long) but from SD card instead of tape. On the other hand, if you do really "serious stuff" you probably already have the most convenient SD card solution like [ZXpand](https://www.tindie.com/products/easypcb/zxpand-zx81-timex-1000-sd-card-interface-zxpand/) (storage, sound and joystick in one). However, for most of users, the simplest solution would be to connect a device that lets you choose from collection of best programs and games that you can run in no time (as a matter of fact, there was a cartridge solution [TS 1510](https://www.timexsinclair.com/product/ts-1510-cartridge-player/index.html) but there were only four cartridges released).

The goal of this project was to build a device that can be easily connected to any ZX81 / Timex 1000, has a 16KB RAM pack (in case you don't have one or don't want to connect another extension) and allows to load instantly one of 100 best program/games. I have found similar device on eBay but it has certain disadvantages: it's much bigger in size then needed, utilize SPI EEPROMs which requires Z80 PIO chip and also load slowly, is limited to 16 games and what is most important - it is not open sourced. So I have decided to build my own solution and share it with you.

To build such a device couple of things have to be designed/problems have to be solved:
* What kind of memory chip to use, how many games will fit and how to access the huge ROM memory in tiny little address space of ZX-81? Also we need a list of programs and the most important our control code.
* How to load and run a program into RAM and run it? 
* How to make control code to autorun?
* Don't forget about external 16KB RAM...
* And last but not least - how to make it as small and compact as possible?

So let's start!

## Storing programs and other stuff

There are two options for DIP memory chips: 
* UV EPROMs 27C800 and 27C160 which have huge capacity - 1 or 2 MB (assuming average program is 10KB - 100-200 of them will fit). the problem is they are 42-pins ICs with require special socket and special programming adapter
* Flash EEPROMs 39SFS010/020/040 with smaller 128/256/512 KB capacity (approx. 10-50 programs) but 32-pin package and easily programmable.


Here it is. Here it is. Here it is.

Have fun!

Tomek

> [!NOTE]
> **Disclaimer**: This is my project that I’ve built and it works for me. You can do it as well but remember, you’re responsible for your own doings and the consequences, not me.
>
> **Licensed under**: CERN Open Hardware Licence Version 2 - Strongly Reciprocal. Read [CERN-OHL-S](https://ohwr.org/cern_ohl_s_v2.txt)
