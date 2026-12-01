-- Decodeur d'adresse de l'UART (section 5.6, tableau 3), structurel.
--   ADDR  R/W  Action                    Signal
--   00    1    DONNEES <- RDR            LireRDR
--   00    0    TDR <- DONNEES            EcrireTDR
--   01    1    DONNEES <- SCSR           LireSCSR
--   01    0    (aucune action)           -
--   1d    1    DONNEES <- SCCR           LireSCCR
--   1d    0    SCCR <- DONNEES           EcrireSCCR
-- Aucune action si UARTSelect = 0. R/W = 1 : lecture, R/W = 0 : ecriture.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity decodeur_adresse is
    port (
        UARTSelect : in  STD_LOGIC;                     -- validation de l'UART
        ADDR       : in  STD_LOGIC_VECTOR(1 downto 0);  -- adresse du registre
        RW         : in  STD_LOGIC;                     -- 1 = lecture, 0 = ecriture
        LireRDR    : out STD_LOGIC;
        EcrireTDR  : out STD_LOGIC;
        LireSCSR   : out STD_LOGIC;
        LireSCCR   : out STD_LOGIC;
        EcrireSCCR : out STD_LOGIC
    );
end decodeur_adresse;

architecture structurel of decodeur_adresse is
begin
    LireRDR    <= UARTSelect and not ADDR(1) and not ADDR(0) and RW;
    EcrireTDR  <= UARTSelect and not ADDR(1) and not ADDR(0) and not RW;
    LireSCSR   <= UARTSelect and not ADDR(1) and ADDR(0) and RW;
    LireSCCR   <= UARTSelect and ADDR(1) and RW;
    EcrireSCCR <= UARTSelect and ADDR(1) and not RW;
end structurel;
