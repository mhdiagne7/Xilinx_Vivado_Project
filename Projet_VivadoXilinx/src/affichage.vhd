-- Affichage decimal du compteur sur les chiffres AN0 et AN4 (boni, section
-- 6.2.3), structurel. Repris du Lab 3, avec une validation d'horloge au
-- lieu de l'horloge de 1 kHz et les chiffres demandes par le projet.
--   BCD1 = unites   -> chiffre AN0
--   BCD2 = dizaines -> chiffre AN4
-- Les 8 chiffres partagent les cathodes : une bascule change de chiffre a
-- chaque impulsion Tick (environ 763 Hz) ; le decodeur dec_7seg du cours
-- pilote les cathodes. Anodes et cathodes actives a l'etat bas.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity affichage is
    port (
        GClock    : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar : in  STD_LOGIC;                     -- reset global, actif a 0
        Tick      : in  STD_LOGIC;                     -- validation de rafraichissement
        Valeur    : in  STD_LOGIC_VECTOR(3 downto 0);  -- compteur (0 a 15)
        BCD1      : out STD_LOGIC_VECTOR(3 downto 0);  -- unites
        BCD2      : out STD_LOGIC_VECTOR(3 downto 0);  -- dizaines
        SEG       : out STD_LOGIC_VECTOR(6 downto 0);  -- cathodes CA..CG
        AN        : out STD_LOGIC_VECTOR(7 downto 0)   -- anodes AN0..AN7
    );
end affichage;

architecture structurel of affichage is

    component bin_bcd
        port (
            v                : in  STD_LOGIC_VECTOR(3 downto 0);
            dizaines, unites : out STD_LOGIC_VECTOR(3 downto 0)
        );
    end component;
    component dec_7seg
        port (
            i_hexDigit : in STD_LOGIC_VECTOR(3 downto 0);
            o_segment_a, o_segment_b, o_segment_c, o_segment_d, o_segment_e,
            o_segment_f, o_segment_g : out STD_LOGIC
        );
    end component;
    component enARdFF_2
        port (
            i_resetBar  : in  STD_LOGIC;
            i_d         : in  STD_LOGIC;
            i_enable    : in  STD_LOGIC;
            i_clock     : in  STD_LOGIC;
            o_q, o_qBar : out STD_LOGIC
        );
    end component;

    signal diz, uni, chiffre : STD_LOGIC_VECTOR(3 downto 0);
    signal sel, selb         : STD_LOGIC;   -- 0 = unites (AN0), 1 = dizaines (AN4)

begin

    CONV : bin_bcd port map (v => Valeur, dizaines => diz, unites => uni);

    BASC : enARdFF_2 port map (i_resetBar => GResetBar, i_d => selb, i_enable => Tick,
                               i_clock => GClock, o_q => sel, o_qBar => selb);

    BITS : for i in 0 to 3 generate
        chiffre(i) <= (uni(i) and selb) or (diz(i) and sel);
    end generate;

    DEC : dec_7seg port map (i_hexDigit => chiffre,
                             o_segment_a => SEG(0), o_segment_b => SEG(1), o_segment_c => SEG(2),
                             o_segment_d => SEG(3), o_segment_e => SEG(4), o_segment_f => SEG(5),
                             o_segment_g => SEG(6));

    AN(0) <= sel;                       -- unites, allume quand sel = 0
    AN(4) <= selb;                      -- dizaines, allume quand sel = 1
    AN(3 downto 1) <= (others => '1');
    AN(7 downto 5) <= (others => '1');
    BCD1 <= uni;
    BCD2 <= diz;

end structurel;
