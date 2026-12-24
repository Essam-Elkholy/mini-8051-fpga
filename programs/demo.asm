; test program for all instructions
        ORG 00H

START:
        NOP
        MOV A, #05H
        MOV R0, #03H
        MOV R1, #04H
        CLR C

LOOP:
        ADD A, #05H
        DJNZ R0, LOOP

        MOV 30H, A
        MOV R0, #05H
        ADD A, R0
        SUBB A, R1
        INC A
        ANL A, #0FH
        RL A
        MOV 31H, A
        MOV A, 30H
        ANL A, #00H
        JZ DONE
        MOV A, #0FFH

DONE:
        MOV A, 31H
        SJMP START
        END
