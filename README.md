# ZX81-AllROMs

## Why?
Let's assume, you are Sinclair retro computers fan. As such, you probably have on your shelves, not only glorious ZX Spectrum 48K machine but also its predecessor ZX-81, which had very limited capabilities (1KB of RAM, no color and no sound) but also has its place if computer history (1.5 million units sold). As it's hopefully in a working condition, it would be nice - from time to time - to run a program or play a game. 

If you are a real fan you would probably load it from original tape (assuming you have such a collection). A bit lighter solution would be to use modern tape recorder replacement like [Maxduino](https://lotharek.pl/productdetail.php?id=409) that allows to load program in a old fashion (long) style but from SD card. On the other hand, if you do "serious stuff" on the machine you probably already have most convenient SD card solution like [ZXpand](https://www.tindie.com/products/easypcb/zxpand-zx81-timex-1000-sd-card-interface-zxpand/) (storage, sound and joystick in one). However, for most of users having a device that have, let's say, 100 of best programs and games you may run in no time, would be the simplest solution. As a matter of fact there was a cartridge solution Timex 1510 - for US Timex 1000 machine - however there only four cartridges released.

The goal of this project is to build a solution/device that can be easily connected to any ZX-81, has a 16KB RAM pack (in case you don't have one or don't want to connect another extension) and allows to load instantly one of 100 best games for it. I have found similar device on [eBay]() but it has certain disadvantages: it is bigger then needed, utilize SPI EEPROMs which requires Z80 PIO chip, is limited to 16 games and what is most important - it is not open sourced. So I have decided to build my own solution and share it with you.

## Solution

Here it is.
