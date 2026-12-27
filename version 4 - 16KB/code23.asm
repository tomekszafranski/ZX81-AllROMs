;------------------------------------------------------------------------------
;
;   			ZX81 ALLROMs 
;               by tommy.sz
;				v23
;
;               https://github.com/tomekszafranski/ZX81-AllROMs
;
;				Dec 2026
;
;               v18 - comments added, tested by Miroslav
;               v19 - comments added, checking Shift key at startup (no menu)
;				v20 - navigation keys displayed only if more then one page
;                   - KSCAN result checked in L instead of H (Shift problem)
;                   - pressed key cleared before running program
;				v21 - calls to routines different in ROM v1 (SLOW, D_BOUNCE) fixed
;				v22 - NEW command doesn't trigger menu, only reset does 
;					  (requires GAL update, older code will not run)
;               v23 - NEW command: checking up to 32KB RAM
;                   - program quits if less then 16KB RAM
;					- startup routines reorganized
;
;------------------------------------------------------------------------------

;system routines (independent on ROM version)
SLOW_FAST       EQU   0207h           
KSCAN			EQU   02BBh            
SET_FAST        EQU   02E7h           
NEXT_LINE 		EQU   0676h          
FINDCHR		    EQU   07BDh           
LINE_ADDR       EQU   09D8h            
CLS				EQU   0A2Ah            

;system variables
ERR_NR          EQU   4000h
RAMTOP          EQU   4004h
MODE            EQU   4006h
VERSN           EQU   4009h
D_FILE      	EQU   400Ch 
DF_CC           EQU   400Eh 
VARS            EQU   4010h        
UNUSED_1        EQU   4021h
LAST_K  		EQU   4025h           
DEBOUNCE  		EQU   4027h            
NXTLIN  		EQU   4029h          
UNUSED_2        EQU   407Bh
UNUSED_3        EQU   407Ch          

PROGRAM         EQU   407Dh

_SYS_VARS       EQU   4000h
_ERR_NR         EQU   0
_FLAGS          EQU   1
_MODE           EQU   6
_CDFLAG         EQU   59

;definitions
; PROGRAM 		Program or game in *.P (P-file) format located in ROM 
; CODE SPACE    first 4KB of custom ROM (2000h-2FFFh) that contains this code for menu
;               (however in currect version only 1.5KB 2200-27FFh is decoded and used) 
;				leaving rest for other use
; WINDOW     	second 4KB of custom ROM (3000h-3FFFh) where ROM selected part of ROM content 
;				is visible based on set bank number 
; BANK  		8-bit number describing which 4KB element of ROM (containing programs) 
;				is visible in WINDOW area (0..256) x 4KB = 0..1024 KB of ROM, 
;				bank=1 is directory, bank=2+ programs
; DIRECTORY 	4KB section of ROM (bank=1) that contains list of programs in ROM, 
;				for convenience size is limited to 144 entries (9 pages x 16 programs)
; ENTRY 		28-bytes element of a dictionary, containing program details: name, size, etc.
; MENU			screen content with a list of program to choose from and navigation
; PAGE       	as there are more programs then can fit on one screen 

;program constants
MAX_N_ENTRIES   EQU   144              ;max number of entries in directory
DIR_ENTRY_LEN   EQU   28               ;length of directory entry  
BANK_REG        EQU   7Fh              ;IO address of bank register
WINDOW_ADDR     EQU   3000h            ;address of window (second 4K of custom ROM)
WINDOW_SIZE     EQU   1000h            ;size of window
DESTINATION_RAM EQU   VERSN            ;address in RAM where program should be copied
NEW_MARKER      EQU   579Ah            ;marker for NEW command

;directory entry structure:
; byte 0 		'#' marks valid entry
; bytes 1-18 	program name filled with spaces (ASCII)
; bytes 19-20  	starting KB of program in ROM (8..1023)
; byte 21  		program size in KB (aligned to full KB), assumed max 16 KB
; bytes 22-23 	program size in bytes
; bytes 24-25 	auto start line number if set or zero 
; bytes 26-27 	FFh, not used

;program variables for menu display/navigation
N_PROGRAMS      EQU   UNUSED_1         ;number of programs found
N_PAGES         EQU   UNUSED_2         ;number of pages
PAGE_N          EQU   UNUSED_3         ;current page number
SCR_POS_ADDR    EQU   DF_CC            ;address of current expanded screen position

;program variables for copy/run program
;can't be stored above 4009h because copied p-file will overwrite it
;stored in 4000h-4008h area that will be set up just before return 
BANK_N          EQU   MODE             ;current bank number 
N_BYTESLEFT     EQU   ERR_NR           ;number of bytes left to copy (word) 





				ORG   2000h 
				DEFS  512, 0FFh ;empty, not used, decoding starts at 2200h
				
				ORG   2200h
				DEFS  512-64, 0 ;empty, not used, within decoded area


;------------------------------------------------------------------------------
;               'NEW' COMMAND routine area
;               16 bytes - actived when access to 03C0h-03CFh is detected
;------------------------------------------------------------------------------		

				ORG   23C0h
				
L03C0:			;end of 'PROGRAM NAME' subroutine
				SET   7,(HL)           
				RET
				
L03C3:			;'NEW' COMMAND routine
				CALL  SET_FAST         
				;LD    BC,(RAMTOP)     ;original (4 bytes)
				CALL  CustomNEW        ;replacement
				NOP                    ;replacement
				DEC   BC              
				
L03CB:			;start of RAM-CHECK routine
				LD    H,B              
				LD    L,C
				LD    A,3Fh
				DEFB  36h              ;first byte of LD (HL),02h


;------------------------------------------------------------------------------
;               startup routines
;				48 bytes
;------------------------------------------------------------------------------	

				ORG   23D0h
				
CustomInit:		LD    (VARS),HL        ;instr. that was replaced by jump at 040Dh

				;check if this init is because of NEW (marker set) or start/reset
				LD    A,D              
				CP    hi(NEW_MARKER)  
				JR    NZ,L00
				LD    A,E
				CP    lo(NEW_MARKER)
				JP    Z,0410h	
				
				;check Shift key - if pressed during start/reset, jump back to original 
				;initialization routine and Basic, if not, proceed to custom code 
L00:			LD    A,0FEh		   
				IN    A,(0FEh)
				RRA                    
				CALL  KEYDBOUNCE
				JP    NC,0410h	    
				
				;check if at least 16KB of RAM
				LD    A,(RAMTOP+1)
				CP    7Fh	
				JP    C,0410h							

				;this is continuation of initialisation routine from autorun
				;code at 0410h-0415h (CALL CLEAR, CALL CURSOR-IN) is different for ROM v1 and v2
				;so for jump to CLEAR we use its actual address in ROM 
				LD    HL,L01        ;return addr when RET from CLEAR
				PUSH  HL
				LD    HL,(0411h)       ;addr of CALL CLEAR argument in ROM
				JP    (HL)             ;jump instead of call, return to addr on stack
L01:			CALL  SLOW_FAST        
				;initialisation routine is finished
				;it was executed in full except for CALL CURSOR-IN 	
				
				JR    AlmostThere
				NOP
				NOP
			
			
;------------------------------------------------------------------------------
;               End of INITIALISATION routine area (autorun mechanism)
;               16 bytes - actived when access to 0400-040Fh is detected
;------------------------------------------------------------------------------

				ORG   2400h           
				
				;these are original 16 bytes located at ROM 0400h-040Fh
				;last instruction is replaced with jump
L0400:			LD    HL,PROGRAM
				LD    (D_FILE),HL
				LD    B,19h
L0408:  		LD 	  (HL),76h
				INC   HL
				DJNZ  L0408
				JP    CustomInit       ;this cmd is read at PC=040Dh, jump is long
				
				
;------------------------------------------------------------------------------
;               startup routines cont.
;				16 bytes 
;------------------------------------------------------------------------------	

				ORG   2410h
				
CustomNEW:   	;set NEW marker (in DE)
				LD    DE,NEW_MARKER    ;uses DE, it stays untouched until CLS
				LD    BC,0C000h        ;force checking up to 32KB
				RET                    ;return to original code
				
AlmostThere:    CALL  CLS			   ;also creates expanded screen
				JR    MainProgram
				NOP
				NOP
				NOP
				NOP
 
			
;------------------------------------------------------------------------------
;				ROUTINE: Convert ASCII character to ZX81 code 
;               (must be placed at address xx20h) 

;				parameters: A - ASCII code (32..90)
;				result: A - ZX81 code
;               preserves: all registers (uses additional set)
; 
;               comments: this conversion routine is a compromise beetween: 
;               1) comparing values and modifying them manually based on their 
;				range, which is time consuming and must be performed for every 
;				displayed char
;               2) not using conversion at all, using ZX81 codes, but this 
;				requires putting them in all the places and would make code 
;				difficult to understand
;------------------------------------------------------------------------------			
				
				ORG   2420h

				DEFB  0x00, 0x0F, 0x0B, 0x0F, 0x0D, 0x0F, 0x0F, 0x0F
				DEFB  0x10, 0x11, 0x17, 0x15, 0x1A, 0x16, 0x1B, 0x18
				DEFB  0x1C, 0x1D, 0x1E, 0x1F, 0x20, 0x21, 0x22, 0x23
				DEFB  0x24, 0x25, 0x0E, 0x19, 0x13, 0x14, 0x12, 0x0F 
				DEFB  0x0F, 0x26, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x2C
				DEFB  0x2D, 0x2E, 0x2F, 0x30, 0x31, 0x32, 0x33, 0x34
				DEFB  0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x3B, 0x3C
				DEFB  0x3D, 0x3E, 0x3F;, 0x0F, 0x0F, 0x0F, 0x0F, 0x0F
				;DEFB  0x0C, 0x26, 0x27, 0x28, 0x29, 0x2A, 0x2B, 0x2C
				;DEFB  0x2D, 0x2E, 0x2F, 0x30, 0x31, 0x32, 0x33, 0x34
				;DEFB  0x35, 0x36, 0x37, 0x38, 0x39, 0x3A, 0x3B, 0x3C
				;DEFB  0x3D, 0x3E, 0x3F, 0x0F, 0x0F, 0x0F, 0x0F, 0x0F
				
ASCII2ZX81:		EXX        
				LD    H,24h
				LD    L,A              ;assumes ASCII char in A = 32..90
				LD    A,(HL)
				EXX
				RET
				
				
;------------------------------------------------------------------------------	
;				MAIN PROGRAM
;               Displays menu and let user choose program to run
;------------------------------------------------------------------------------	
				
MainProgram:	;set bank to 1 (program directory)
				LD    A,1
				OUT   (BANK_REG),A 

				;count directory entries (number of programs)
				LD    HL,WINDOW_ADDR   ;start of directory
				LD    DE,DIR_ENTRY_LEN ;length of one entry
				LD    B,MAX_N_ENTRIES  ;counter counting downwards
L02:			LD    A,(HL)           ;check first byte of an entry
				CP    35               ;if not '#' end of list assumed
				JR    NZ,L03
				ADD   HL,DE            ;move to next entry
				DJNZ  L02              ;loop if no more then max entries
L03:        	LD    A,MAX_N_ENTRIES             
                SUB   B                ;calc number of entries from counter
				LD    (N_PROGRAMS),A   

				;calculate number of pages needed for found programs
				;n_pages = (n_programs / 16) + (n_programs % 16 > 0)
				LD    A,(N_PROGRAMS)
				SRL   A                 
				SRL   A
				SRL   A
				SRL   A
				LD    B,A
				LD    A,(N_PROGRAMS)
				AND   0Fh
				JR    Z,L04
				INC   B                 
L04:        	LD    A,B
				LD    (N_PAGES),A       

				;draw empty menu on screen
				;also display total number of programs and number of pages
				CALL  DRAWMENU         

                ;set current menu page to 1
				LD    A,1
				LD    (PAGE_N),A        
				
MainLoop:		CALL  DRAWPAGE
MainLoopKeys:	CALL  KEYGETPRESSED
				
NextPage:  		CP    51               ;key N
				JR	  NZ,PrevPage
				LD    A,(PAGE_N)       ;check if current page < max page num
				LD    B,A
				LD    A,(N_PAGES)
				CP    B
				JR    Z,MainLoopKeys
				INC   B
				LD    A,B
				LD    (PAGE_N),A
				JR    MainLoop
				
PrevPage:  		CP    53               ;key P
				JR    NZ,FirstPage
				LD    A,(PAGE_N)       ;check if page num > 1
				LD    B,A
				LD    A,1
				CP    B
				JR    Z,MainLoopKeys
				DEC   B
				LD    A,B
				LD    (PAGE_N),A
				JR    MainLoop
				
FirstPage:		CP    56               ;key S
				JR    NZ,LastPage
				LD    A,(PAGE_N)       ;check if page num <> 1
				CP    1
				JR    Z,MainLoopKeys
				LD    A,1
				LD    (PAGE_N),A
				JR    MainLoop
				
LastPage: 		CP    49               ;key L
				JR    NZ,ProgramKey
				LD    A,(PAGE_N)       ;check if page num < max page
				LD    B,A
				LD    A,(N_PAGES)
				CP    B
				JR    Z,MainLoopKeys
				LD    (PAGE_N),A
				JR    MainLoop
				
ProgramKey:		CP    44               ;keys 0-9,A-F
				JR    NC,QuitKey
				SUB   28               ;A = 0..15
				CALL  ENTRYADDR        ;calc address of entry in directory based on A
				LD    A,(HL)
				CP    35               ;check if entry exists (not pass the end)
				JR    NZ,MainLoopKeys
				PUSH  HL               ;preserve address in HL for runing program
				CALL  KEYCLEARSTATE
				JP    RUNPROGRAM       ;HL is on stack!

QuitKey:		CP    54               ;key Q
				JR    NZ,MainLoopKeys
				CALL  KEYCLEARSTATE
				JP    0413h            ;jump to CALL CURSOR-IN that we skipped and continue
				
				;END OF MAIN PROGRAM


;------------------------------------------------------------------------------
;               PROCEDURE: Display menu header and footer (empty menu)
;               no parameters
;------------------------------------------------------------------------------

DRAWMENU:		LD    DE,TextLine00
				CALL  DISPLAYTXT3
				LD    DE,TextLine01
				CALL  DISPLAYTXT3
				LD    DE,TextLine02
				CALL  DISPLAYTXT3	
				
				LD    DE,TextLine21
				CALL  DISPLAYTXT3
				LD    DE,TextLine22
				CALL  DISPLAYTXT3
				
				;display number of programs
				LD    BC,001Dh         ;at 0,29
				CALL  CURSORAT
				LD    A,(N_PROGRAMS)
				LD    E,1              ;display leading zeros
				CALL  PRINTDEC8
				
                ;display number of pages (assumes < 10)
				LD    BC,011Fh         ;at 1,31
				CALL  CURSORAT
				LD    A,(N_PAGES)
				ADD   '0'
				CALL  DISPLAYCHAR

				;display navigation keys if more pages then 1
				CP    1Dh              ;'1' in ZX81 code (effect of DISPLAYCHAR)
				RET   Z
				LD    DE,TextLine23
				CALL  DISPLAYTXT3	
				RET


;------------------------------------------------------------------------------
;               PROCEDURE: Display given menu page
;------------------------------------------------------------------------------

DRAWPAGE:		;display page number
				LD    BC,011Dh         ;at 1,29
				CALL  CURSORAT
				LD    A,(PAGE_N)
				ADD   '0'              ;assumes page number < 10
				CALL  DISPLAYCHAR
				
				;get address in directory for first item on the page
				XOR   A                ;relative (on page) entry number 0
				CALL  ENTRYADDR
				
				LD    B,0              ;items counter on page (0..15)
		
ListLoop:       ;position cursor at begin of list line number in B
				PUSH  BC  			   ;preserve counter
                LD    A,B
				ADD   4                ;start row 
				LD    B,A
				LD    C,2              ;start column
				CALL  CURSORAT
				POP   BC
				
				;check if there is entry in directory for this position
				;if so - display it, if not - display empty line
				LD    A,(HL)           
				CP    35               ;'#' marks valid entry
				JR    Z,DisplayEntry
				
DisplayEmpty:   ;display empty line (to delete earlier content)	
				PUSH  BC
				LD    DE,EmptyLine
				CALL  DISPLAYTXT2
				POP   BC
				LD    DE,DIR_ENTRY_LEN ;directory pointer in HL will be moved to next entry
				JR    NextEntry
				
DisplayEntry:	;display directory entry
				;first, display key for this entry   			 
				LD    A,B
				CP    10
				JR    NC,L05
				ADD   '0' 
				CALL  DISPLAYCHAR
				JR    L06
L05:         	ADD   55               ;code for 'A'-10
                CALL  DISPLAYCHAR
				
L06:			LD    A,' '
				CALL  DISPLAYCHAR
				LD    A,'-'
				CALL  DISPLAYCHAR
				LD    A,' '
				CALL  DISPLAYCHAR
				
				;display program name 
				PUSH  BC
				INC   HL			   ;first byte is '#' marker
				EX    DE,HL
				LD    BC,12FFh         
				CALL  DISPLAYTXT1
				EX    DE,HL
				POP   BC 
				 
				LD    A,' '
				CALL  DISPLAYCHAR
				LD    A,' '
				CALL  DISPLAYCHAR 
				
				;display program size from directory (assumes < 16K)
				INC   HL			   ;move two bytes to starting KB
				INC   HL
				LD    A,(HL)		   ;get number of KB
				CP    10
				JR    C,L07
				PUSH  AF
				LD    A,'1'
				CALL  DISPLAYCHAR
				POP   AF
				SUB   10
				JR    L08
L07:         	PUSH  AF
				LD    A,' '
				CALL  DISPLAYCHAR 	
                POP   AF				
L08:			ADD   '0'
				CALL  DISPLAYCHAR 
				
				LD    A,'K'
				CALL  DISPLAYCHAR
				LD    A,'B'
				CALL  DISPLAYCHAR
				         
				LD    DE,DIR_ENTRY_LEN-21 ;distance to next entry
				
NextEntry:		ADD   HL,DE            ;move pointer to next entry
				INC   B                ;next line
				LD    A,B
				CP    16               ;number of displayed lines < 16?
				JP    NZ,ListLoop
				RET


;------------------------------------------------------------------------------
;               PROCEDURE: Run choosen program  
;
;				parameters: HL - address of entry in directory for chosen program
;				results: does not return
;------------------------------------------------------------------------------

RUNPROGRAM: 	;HL is already set to an address of entry for chosen program
				;and its value has been pushed on stack
				
				;copy program from ROM to RAM
				CALL  SET_FAST       
				CALL  COPYPROGRAM
				POP   HL               ;restore entry address
				
				;check if program has start line number set in its entry
				LD    A,1              ;bank=1 directory 
				OUT   (BANK_REG),A
				LD    DE,24            ;move to program paramaters 
				ADD   HL,DE
				LD    E,(HL)           ;load start line to DE
				INC   HL
				LD    D,(HL)
				LD    A,E              ;check if not zero
				OR    D
				JR    Z,L10
				EX    DE,HL            ;move start line to HL 
				
				;get Basic line addres by its number
				;and set it for copied program
				CALL  LINE_ADDR       
				LD    (NXTLIN),HL
				
L10:			;set system variables in 4000h-4008h area
				LD    (IY+_ERR_NR),0FFh      
				LD    (IY+_FLAGS),0C0h    
				LD    (IY+_MODE),00h  		
				;other variables are: RAMTOP, ERR_SP - set during init
				;PPC - not set				
		
				LD    HL,NEXT_LINE     ;put NEXT_LINE of stack
				PUSH  HL              		
				;JP    SLOW            ;SLOW address depends on ROM version 
				SET	  6,(IY+_CDFLAG)   ;so we copy its 2 lines here
				JP	  SLOW_FAST        ;jump to routine and RET to NEXT_LINE


;------------------------------------------------------------------------------
; 				PROCEDURE: Copy program from ROM to RAM
;
;				parameters: HL - address of entry in directory for the program
;				results: copied bytes
;------------------------------------------------------------------------------

COPYPROGRAM:    ;HL is set to address of an entry
				;move pointer to program details
CopyPrep:		LD    BC,19
				ADD   HL,BC
				
				;bank is already set to 1 (to access directory)				
				;get info from directory
				;read starting KB of program (byte 0 and 1)
				;and calculate bank number 
				LD    C,(HL)
				INC   HL
				LD    B,(HL)
				INC   HL
				
                PUSH  BC               ;store for next calculation
				SRL   B                ;BC >> 2
				RR    C             
				SRL   B
				RR    C
				LD    A,C
				LD    (BANK_N),A   
				
				;skip size in KB (in directory)
				INC   HL     
				
				;read program size in bytes 
				LD    C,(HL)    
				INC   HL
				LD    B,(HL)
				LD    (N_BYTESLEFT),BC
						
				;DE - source address to copy from
				;WINDOW_START + block*1024
				POP   BC
				LD    A,C
				AND   3
				SLA   A                ;move 2 bits left which after loading 
				SLA   A                ;to MSB means 10 bits which is 1024 times
				LD    B,A
				LD    C,0             
                LD    HL,WINDOW_ADDR
                ADD   HL,BC	
				EX    DE,HL
				
				;BC - max possible number of bytes to copy
				LD    HL,WINDOW_ADDR+WINDOW_SIZE
				AND   A                ;zero C flag
				SBC   HL,DE
				LD    B,H
				LD    C,L
				
				;DE - destination addr for copy 
				;HL - address of source in window
				LD    HL,DESTINATION_RAM	
				EX    HL,DE

CopyLoop:       ;set needed bank number
				LD    A,(BANK_N)     
				OUT   (BANK_REG),A
					
				;BC = calculate, number of bytes to copy is this round (4096 or less)
				;HL = remaing bytes to copy after copying BC bytes
				PUSH  HL
				LD    HL,(N_BYTESLEFT)
                AND   A                ;zero C flag
				SBC	  HL,BC       
				JR    NC,L11 
				LD    BC,(N_BYTESLEFT)
				LD    HL,0             ;BC = HL bytes to copy, remaining 0
L11:			LD    (N_BYTESLEFT),HL
				POP   HL
				LDIR

CopyNext:       ;if bytes left to copy is zero, means copying id done
				LD    HL,(N_BYTESLEFT)
				LD	  A,H
				OR    L 
				RET   Z

				;next start (HL) is always begining of window
				;and requested transfer size is always full 4KB
				;bank number is set to next one
				LD    HL,BANK_N
				INC   (HL)
				LD    HL,WINDOW_ADDR
				LD    BC,WINDOW_SIZE
				JR    CopyLoop


;------------------------------------------------------------------------------
; 				ROUTINE: Calculate address of entry for chosen program
;
;				params: A - relative (on page) number of chosen entry/program
;				results: HL - address of entry for chosen program 
;				preserves: BC, DE, uses: AF
;------------------------------------------------------------------------------

ENTRYADDR:      ;having realtive entry number on page in A (0..15)
				;calculate absolute entry number (0..MAX-1)
				;A = (PAGE-1)*16 + A
				PUSH  BC
				LD    B,A
				LD    A,(PAGE_N)      
				DEC   A
				SLA   A
				SLA   A
				SLA   A
				SLA   A
				ADD   B
				
	   			;having absolute entry number 
				;calculate absolute address for given entry in ROM
				;HL = START + A * DIR_ENTRY_LEN
				LD    HL,WINDOW_ADDR
				LD    C,A
				LD    B,0
				LD    A,DIR_ENTRY_LEN
L12:		    ADD   HL,BC
				DEC   A
				JR    NZ,L12
				POP   BC
				RET


;------------------------------------------------------------------------------
;               ROUTINE: Wait for key pressed, Clear key state
;------------------------------------------------------------------------------

KEYGETPRESSED:	;wait for key released
L20:			CALL  KSCAN            ;scan keyboard - result in HL
				LD    A,L              ;anything pressed?
				CP    0FFh             ;check for L = $FF -> nothing pressed
				JR    NZ,L20
				;wait for key pressed
L21:			CALL  KSCAN            ;scan keyboard - reult in HL
				LD    A,L              ;anything pressed?
				CP    0FFh             ;check for L != $FF -> sth pressed
				JR    Z,L21
				LD    B,H             
				LD    C,L              ;move result to BC for FINDCHR
				CALL  FINDCHR          ;FINDCHR changes key position to key code
				LD    A,(HL)   
				RET

KEYCLEARSTATE: 	;wait for released
L22:			CALL  KSCAN            ;scan keyboard - result in HL
				LD    A,L              ;anything pressed?
				CP    0FFh             ;check for L = $FF -> nothing pressed
				JR    NZ,L22
				;wipe keyboard state, so BASIC doesn't process anything leftover
				LD 	  HL,0FFFFh
				LD	  (LAST_K),HL      ;clear LAST_K 
				CALL  KEYDBOUNCE
				RET           
	
KEYDBOUNCE:		;this is D_BOUNCE routine at 0F4Bh - which has different address
				;in ROM v1 and v2 - we save time by copying it here
				RES	  0,(IY+_CDFLAG)   
				LD    A,0FFh           
				LD    (DEBOUNCE),A     
				RET
	
	
;------------------------------------------------------------------------------
;               ROUTINE: POSITIONING ON SCREEN 'AT' COMMAND
;
;				parameters: BC - row 0..23 (B), column 0..31 (C)
;				results: address of given screen pos stored in SCR_POS_ADDR
;				uses: AF, preserves: DE, HL
;------------------------------------------------------------------------------

CURSORAT:		PUSH  DE
				PUSH  HL
				LD    HL,(D_FILE)      ;get begining of screen data
        		INC   HL               ;skip begining end char
				LD    A,B             
				OR    A
				JR    Z,L31
				LD    DE,33            ;32 chars + end $76 
L30:			ADD   HL,DE         
				DJNZ  L30
L31:			ADD   HL,BC    
				LD    (SCR_POS_ADDR),HL ;we store position
				POP   HL
				POP   DE
				RET
					
				
;------------------------------------------------------------------------------
;   			ROUTINE: Display ASCII character 
;				directly to memory, basing on current position in SCR_POS_ADDR
;
;				parameters: A - ASCII character to display
;				preserves: BC, DE, HL
;------------------------------------------------------------------------------			   
				
DISPLAYCHAR:    PUSH  HL
				CALL  ASCII2ZX81	
				LD    HL,(SCR_POS_ADDR)
				LD    (HL),A  
				INC   HL
				LD    (SCR_POS_ADDR),HL
				POP   HL
				RET
				
			
;------------------------------------------------------------------------------
;               ROUTINE: Display text (multi-purpose super-combo)
;
;				There are three entry points for displaying text and 
;				three options to display it (based on combination of parameters)
;
;				Entry points:
; 				- DISPLAYTXT3: read position, read parameters, display 
; 				- DISPLAYTXT2: current position, read parameters, display 
;				- DISPLAYTXT1: current position, parameters are set, display 
;
;				parameters: DE - address of text to be displayed, proceeded 
;				  if needed by position and parameters
;				BC - parameters, if already set
;
; 				Display options (and how to set parameters BC):
;				- "from DE, until value FFh": B=FFh, C=FFh, DE=addr of text(ASCII)  
;				- "from DE, number of chars": B=number, C=FFh, DE=addr of text(ASCII)
;				- "number of char c": B=number, C=char(ZX81), DE not used
;------------------------------------------------------------------------------
			
DISPLAYTXT3:    ;read position of text
				CALL  LoadBCfromDE		
				CALL  CURSORAT
			
DISPLAYTXT2:    ;read display parameters
				CALL  LoadBCfromDE
				
DISPLAYTXT1:	;display text based on parameters
				PUSH  HL
				LD    HL,(SCR_POS_ADDR)
L41:			LD    A,C
				CP    0FFh             ;is C set?
				JR    NZ,L42
				LD    A,(DE)    
				INC   DE
				CP    0FFh             ;is end of string?
				JR    Z,L43
				CALL  ASCII2ZX81
L42:			LD    (HL),A           ;display
                INC   HL
				DJNZ  L41              ;is char counter not zero?
L43:			LD    (SCR_POS_ADDR),HL
				POP   HL
				RET
			
LoadBCfromDE:   ;load BC from (DE) using A
				;used for reading AT position and display parameters
				LD    A,(DE)
				LD    B,A
				INC   DE
				LD    A,(DE)
				LD    C,A
				INC   DE
				RET
				
				
;------------------------------------------------------------------------------
; 				ROUTINE: Display decimal number (1 byte) 
;
; 				parameters: A - number to display
;				   E - print leading zeros (1) or skip (0)
; 				uses: AF, BC, DE
;------------------------------------------------------------------------------

PRINTDEC8:		LD    B,100            
				CALL  DivAndPrint      
				LD    B,10            
				CALL  DivAndPrint     
				ADD   A,'0'           
				CALL  DISPLAYCHAR     
				RET                 
				
DivAndPrint:	LD    D,0              ;D holds current digit (0-9)
L50:			SUB   B                ;A = A-B
				JR    C,L51            ;if B>A (C=1), subtraction is over
				INC   D                ;if not, increase digit
				JR    L50            
L51:			ADD   B                ;rewind last subtraction
				;check if digit in D is leading zero
				LD    C,A              
				LD    A,D              
				OR    A                
				JR    NZ,L52           
				;if digit is zero, check leading zeros flag
				LD    A,E             
				OR    A              
				JR    Z,L53           
L52:			;set flag and display
				LD    E,1              
				LD    A,D              
				ADD   A,'0'            
				CALL  DISPLAYCHAR      
L53:			LD    A,C             
				RET


;------------------------------------------------------------------------------
;               TEXT RESOURCES
;------------------------------------------------------------------------------

TextLine00:		DEFB   0,0, 0FFh,0FFh, "ZX81 PROGRAM LOADER    TOTAL:000", 0FFh
TextLine01:     DEFB   1,4, 0FFh,0FFh, "BY TOMMY.SZ         PAGE:0/0",     0FFh
TextLine02:     DEFB   2,0,   32, 83h, ""
TextLine21:     DEFB  21,0,   32, 03h, ""
TextLine22:     DEFB  22,0, 0FFh,0FFh, "0-9,A-F - RUN PROGRAM   Q - QUIT", 0FFh
TextLine23:     DEFB  23,0, 0FFh,0FFh, "P,N,S,L - PAGE PREV/NXT/1ST/LAST", 0FFh
EmptyLine:      DEFB          28, 00h, ""		
				
;------------------------------------------------------------------------------


				DEFS  2800h-$, 0       ;fill up to 2KB
				DEFS  3000h-$, 0FFh    ;fill up to 4KB
