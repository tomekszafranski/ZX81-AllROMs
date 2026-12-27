#!/usr/bin/env python3

import sys
import os

KB = 1024

MAX_PROGRAM_SIZE = 16*KB  
ALIGNMENT = 1*KB           # every program is aligned to full KB
PROGRAM_NAME_LEN = 18           
DIRECTORY_ENTRY_LEN = 28        
MAX_NUMBER_OF_PROGRAMS = 144
DIRECTORY_SIZE = 4*KB
CODE_SIZE = 4*KB
MIN_ROM_SIZE_KB = 64
MAX_ROM_SIZE_KB = 1024

# files
PROGRAMS_SUBDIR = "PROGRAMS"
CODE_FILENAME = "code.bin"
DIRECTORY_FILENAME = "directory.bin"
PROGRAMS_FILENAME = "programs.bin"
ROM_FILENAME = "allroms.bin"


def main():
    
    # -------------------------------------------------------------------------
    # startup:
    # check arguments and existance of list file and set requested ROM size
    # -------------------------------------------------------------------------
    
    print(f"\nROM BUILDER for ZX81-AllROMs extension by tommy.sz\n")
    
    # display usage info if wrong number of arguments supplied
    if len(sys.argv) < 2 or len(sys.argv) > 3:
        print(f"USAGE: python {sys.argv[0]} programs_list_file [ROM_size_KB]")
        sys.exit(1)
    
    # open input file with list of programs
    input_filename = sys.argv[1]
    if os.path.isfile(input_filename):
        print(f"PROGRAMS LIST: {input_filename}")
    else:
        print(f"ERROR: program list file: '{input_filename}' not found.\n")
        sys.exit(1)
        
    # set requested ROM size    
    max_rom_size_KB = int(sys.argv[2]) if len(sys.argv) == 3 else MIN_ROM_SIZE_KB
    max_rom_size_KB = max(MIN_ROM_SIZE_KB, min(max_rom_size_KB, MAX_ROM_SIZE_KB))
    effective_rom_size_KB = max_rom_size_KB - (CODE_SIZE + DIRECTORY_SIZE) // KB
    print(f"ROM SIZE: {max_rom_size_KB} KB ({CODE_SIZE // KB} KB for code, "
          f"{DIRECTORY_SIZE // KB} KB for directory, max {effective_rom_size_KB} KB for programs)\n")    


    # -------------------------------------------------------------------------
    # preparation:
    # check existance of code file, code size and print info header
    # -------------------------------------------------------------------------
    
    if os.path.isfile(CODE_FILENAME):
        with open(CODE_FILENAME, "rb") as code_file:
            code_content = code_file.read()
            code_size = len(code_content)
            code_padding_size = CODE_SIZE - code_size
    else:
        print(f"ERROR: code file '{CODE_FILENAME}' not found\n")
        sys.exit(1)   
        
    directory_size = MAX_NUMBER_OF_PROGRAMS * DIRECTORY_ENTRY_LEN
    directory_padding_size = DIRECTORY_SIZE - directory_size    
        
    print(
        f"ROM CONTENT:\n"
        f"    NAME                START at hex/KB              SIZE in bytes/KB  TOTAL KB\n"
        f"-------------------------------------------------------------------------------\n"
        f"    (code space)        00000h =   0 KB"
        f"    {code_size:5} + {code_padding_size:4} bytes =  4 KB      4 KB\n"
        f"    (directory)         01000h =   4 KB"
        f"    {directory_size:5} + {directory_padding_size:4} bytes =  4 KB      8 KB"
    )
    
      
    # -------------------------------------------------------------------------
    # main loop:
    # go through list of p-files, read them, calculate sizes, prepare directory 
    # and program file
    # -------------------------------------------------------------------------
    
    program_number = 0
    program_start = CODE_SIZE + DIRECTORY_SIZE # first program starts after code and directory
    
    try:
        with open(input_filename, "r", encoding="utf-8") as list_of_programs, \
             open(DIRECTORY_FILENAME, "wb") as directory_file, \
             open(PROGRAMS_FILENAME, "wb") as programs_file:
             
            for line in list_of_programs:
                
                program_name, _, autorun_line = line.strip().upper().partition(',')
                if not program_name or program_name[0]==';':
                    continue
                
                program_filename = os.path.join(PROGRAMS_SUBDIR, program_name + ".p")
                
                if program_number < MAX_NUMBER_OF_PROGRAMS:
                    program_number += 1
                else:
                    print(f"ERROR: too many programs\n")
                    sys.exit(1)
                    
                try:
                    with open(program_filename, "rb") as source:
                        program_content = source.read()
                except OSError as error:
                    print(f"ERROR: {error}\n")
                    sys.exit(1)

                program_size = len(program_content)
                program_padding_size = (-program_size) % ALIGNMENT
                program_inrom_size = program_size + program_padding_size
                
                if program_size > MAX_PROGRAM_SIZE:
                    print(f"ERROR: program size exceeds {MAX_PROGRAM_SIZE // KB} KB\nSTOP\n")
                    sys.exit(1)
                
                program_name_formatted = program_name.ljust(PROGRAM_NAME_LEN)
                program_name_bytes = (
                    program_name.encode("ascii", errors="replace")[:PROGRAM_NAME_LEN]
                    .ljust(PROGRAM_NAME_LEN, b" ")
                )
                autorun_line_num = int(autorun_line) if len(autorun_line) else 0 
                 
                directory_record = b'#' \
                    + program_name_bytes \
                    + (program_start // KB).to_bytes(2, byteorder="little") \
                    + bytes([program_inrom_size // KB]) \
                    + program_size.to_bytes(2, byteorder="little") \
                    + int(autorun_line_num).to_bytes(2, byteorder="little") \
                    + (b"\xFF" * 2)

                directory_file.write(directory_record)
                
                programs_file.write(program_content)
                programs_file.write(b"\xFF" * program_padding_size)  
                
                print(
                    f"{program_number:2}. {program_name_formatted}"
                    f"  {program_start:05X}h"
                    f" = {(program_start // KB):3} KB"
                    f"    {program_size:5} + {program_padding_size:4} bytes"
                    f" = {(program_inrom_size // KB):2} KB"
                    f" {'*' if autorun_line_num else ' '}"
                    f"  {((program_start + program_inrom_size) // KB):3} KB"
                )
                
                program_start += program_inrom_size
    
                if (program_start // KB) > max_rom_size_KB:
                    print(f"ERROR: {max_rom_size_KB} KB ROM size exceeded\n")
                    sys.exit(1)
    
    except OSError as error:
        print(f"Error scanning files: {error}\n")
        sys.exit(1) 
    
    directory_size = program_number * DIRECTORY_ENTRY_LEN
    directory_padding_size = DIRECTORY_SIZE - directory_size


    # -------------------------------------------------------------------------
    # finalize:
    # merging code, directory and programs into final ROM file
    # -------------------------------------------------------------------------

    try:
        with open(ROM_FILENAME, "wb") as rom_file:
            
            with open(CODE_FILENAME, "rb") as code_file: 
                rom_file.write(code_file.read())
                
            rom_file.write(b"\xFF" * code_padding_size)

            with open(DIRECTORY_FILENAME, "rb") as directory_file:
                rom_file.write(directory_file.read())

            rom_file.write(b"\xFF" * directory_padding_size)

            with open(PROGRAMS_FILENAME, "rb") as programs_file:
                rom_file.write(programs_file.read())

        os.remove(PROGRAMS_FILENAME)
        os.remove(DIRECTORY_FILENAME)
        
        rom_size = os.path.getsize(ROM_FILENAME)

        print(f"\nFile {ROM_FILENAME} size: {rom_size} bytes = {rom_size // 1024} KB\nOK\n")

    except OSError as error:
        print(f"ERROR finalizing ROM: {error}")
        sys.exit(1)


if __name__ == "__main__":
    main()
    