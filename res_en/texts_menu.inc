; Texts of the menu and of the password screen, English (font: res_en/menu_font.bin, the author's font with Latin letters in place of the Russian ones).
; Keep T_PASS at 14 characters; T_MES1 starts at column 3, T_MES3 at column 19.
        MACRO   T_PASS
        DEFB    "Enter password"
        ENDM
        MACRO   T_MES1
        DEFB    "  Password"
        ENDM
        MACRO   T_MES3
        DEFB    " New game"
        ENDM
