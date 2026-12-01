-- Table des messages de debogage, combinatoire (portes ET-OU), structurel.
-- Etat des feux (codage du Lab 3) et message de 6 octets (ASCII) :
--   A = 00 : « Mg_Sr »   B = 01 : « My_Sr »   C = 11 : « Mr_Sg »   D = 10 : « Mr_Sy »
--   suivis du retour chariot (0D).
-- Position du caractere (Indice) : 0 'M' (4D), 1 couleur MS, 2 '_' (5F),
-- 3 'S' (53), 4 couleur SS, 5 retour chariot.
-- Couleurs : 'g' = 67, 'y' = 79, 'r' = 72.
--   couleur MS = g en A, y en B, r en C et D (y1 = 1)
--   couleur SS = r en A et B (y1 = 0), g en C, y en D
-- Mode inverse (Inverse = 1) : les 5 caracteres sont envoyes a l'envers
-- (ex. « rS_gM »), le retour chariot reste a la fin.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity table_messages is
    port (
        Etat      : in  STD_LOGIC_VECTOR(1 downto 0);   -- y1 y0 memorise
        Indice    : in  STD_LOGIC_VECTOR(2 downto 0);   -- 0 a 5
        Inverse   : in  STD_LOGIC;
        Caractere : out STD_LOGIC_VECTOR(7 downto 0)
    );
end table_messages;

architecture structurel of table_messages is

    constant C_M  : STD_LOGIC_VECTOR(7 downto 0) := x"4D";
    constant C_S  : STD_LOGIC_VECTOR(7 downto 0) := x"53";
    constant C_SO : STD_LOGIC_VECTOR(7 downto 0) := x"5F";   -- '_'
    constant C_G  : STD_LOGIC_VECTOR(7 downto 0) := x"67";
    constant C_Y  : STD_LOGIC_VECTOR(7 downto 0) := x"79";
    constant C_R  : STD_LOGIC_VECTOR(7 downto 0) := x"72";
    constant C_CR : STD_LOGIC_VECTOR(7 downto 0) := x"0D";

    signal y1, y0, EtA, EtB, EtC, EtD : STD_LOGIC;
    signal P0, P1, P2, P3, P4, P5     : STD_LOGIC;   -- position decodee
    signal SlotM, SlotCMS, SlotSO, SlotS, SlotCSS, SlotCR : STD_LOGIC;
    signal CoulMS, CoulSS             : STD_LOGIC_VECTOR(7 downto 0);

begin

    y1 <= Etat(1);  y0 <= Etat(0);
    EtA <= not y1 and not y0;
    EtB <= not y1 and y0;
    EtC <= y1 and y0;
    EtD <= y1 and not y0;

    -- Decodeur de la position (3 -> 6)
    P0 <= not Indice(2) and not Indice(1) and not Indice(0);
    P1 <= not Indice(2) and not Indice(1) and Indice(0);
    P2 <= not Indice(2) and Indice(1) and not Indice(0);
    P3 <= not Indice(2) and Indice(1) and Indice(0);
    P4 <= Indice(2) and not Indice(1) and not Indice(0);
    P5 <= Indice(2) and not Indice(1) and Indice(0);

    -- Choix de la case du message (ordre normal ou inverse)
    SlotM   <= (P0 and not Inverse) or (P4 and Inverse);
    SlotCMS <= (P1 and not Inverse) or (P3 and Inverse);
    SlotSO  <= P2;
    SlotS   <= (P3 and not Inverse) or (P1 and Inverse);
    SlotCSS <= (P4 and not Inverse) or (P0 and Inverse);
    SlotCR  <= P5;

    -- Couleurs selon l'etat, puis multiplexeur ET-OU de l'octet
    BITS : for i in 0 to 7 generate
        CoulMS(i) <= (C_G(i) and EtA) or (C_Y(i) and EtB) or (C_R(i) and y1);
        CoulSS(i) <= (C_R(i) and not y1) or (C_G(i) and EtC) or (C_Y(i) and EtD);
        Caractere(i) <= (C_M(i) and SlotM) or (CoulMS(i) and SlotCMS) or (C_SO(i) and SlotSO)
                        or (C_S(i) and SlotS) or (CoulSS(i) and SlotCSS) or (C_CR(i) and SlotCR);
    end generate;

end structurel;
