-- Compteur N bits avec remise a zero synchrone, structurel.
--  * RAZ = 1 : le compteur est force a 0 (prioritaire) ;
--  * Inc = 1 : le compteur avance de 1 (et revient a 0 apres 2^N - 1) ;
--  * sinon   : il garde sa valeur.
-- N bascules enARdFF_2 et un incrementeur de N demi-additionneurs ;
-- pour chaque bit : D = (C + 1).RAZ', validation = Inc + RAZ.
-- Utilise pour les compteurs de bits de l'emetteur et du recepteur, le
-- compteur de suréchantillonnage du recepteur et l'indice de caractere.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity compteur_n is
    generic (N : positive := 4);
    port (
        GClock    : in  STD_LOGIC;                        -- horloge globale 100 MHz
        GResetBar : in  STD_LOGIC;                        -- reset global, actif a 0
        RAZ       : in  STD_LOGIC;                        -- remise a zero synchrone
        Inc       : in  STD_LOGIC;                        -- comptage
        Valeur    : out STD_LOGIC_VECTOR(N - 1 downto 0)
    );
end compteur_n;

architecture structurel of compteur_n is

    component enARdFF_2
        port (
            i_resetBar  : in  STD_LOGIC;
            i_d         : in  STD_LOGIC;
            i_enable    : in  STD_LOGIC;
            i_clock     : in  STD_LOGIC;
            o_q, o_qBar : out STD_LOGIC
        );
    end component;

    component demi_additionneur
        port (a, b : in STD_LOGIC; s, c : out STD_LOGIC);
    end component;

    signal Cpt, CptB : STD_LOGIC_VECTOR(N - 1 downto 0);
    signal S, D      : STD_LOGIC_VECTOR(N - 1 downto 0);
    signal Ret       : STD_LOGIC_VECTOR(N downto 0);
    signal Valide    : STD_LOGIC;

begin

    Ret(0) <= '1';
    Valide <= Inc or RAZ;
    BITS : for i in 0 to N - 1 generate
        HA : demi_additionneur port map (a => Cpt(i), b => Ret(i), s => S(i), c => Ret(i + 1));
        D(i) <= S(i) and not RAZ;
        FF : enARdFF_2 port map (i_resetBar => GResetBar, i_d => D(i), i_enable => Valide,
                                 i_clock => GClock, o_q => Cpt(i), o_qBar => CptB(i));
    end generate;

    Valeur <= Cpt;

end structurel;
