; Texts of the menu and of the password screen (font: gfx/menu_font.png, KOI-7 layout).
; Keep T_PASS at 14 characters; T_MES1 starts at column 3, T_MES3 at column 19.
        MACRO   T_PASS
        DEFB    "Wwedite parolx"
        ENDM
        MACRO   T_MES1
        DEFB    "Wwesti parolx"
        ENDM
        MACRO   T_MES3
        DEFB    "Nowaq igra"
        ENDM
