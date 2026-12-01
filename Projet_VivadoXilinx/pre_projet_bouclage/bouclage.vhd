-- Pre-projet : bouclage USB-UART de la Nexys A7-100T.
-- Tout caractere recu du PC sur RxD (UART_TXD_IN, C4) est renvoye tel quel
-- sur TxD (UART_RXD_OUT, D4) : le terminal affiche donc l'echo des touches.
-- LD0 s'allume quand des bits arrivent (ligne au repos = 1, donc LED eteinte).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity bouclage is
    port (
        RxD  : in  STD_LOGIC;   -- du PC
        TxD  : out STD_LOGIC;   -- vers le PC
        LED0 : out STD_LOGIC    -- activite
    );
end bouclage;

architecture flot of bouclage is
begin
    TxD  <= RxD;
    LED0 <= not RxD;
end flot;
