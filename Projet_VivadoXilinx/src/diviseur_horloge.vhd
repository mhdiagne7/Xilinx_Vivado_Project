-- Diviseur d'horloge a validation (repris du Lab 4, generalise), comportemental
-- (permis pour les diviseurs d'horloge, section 8 de l'enonce). Il ne cree
-- pas de nouvelle horloge : il produit une validation Tick = 1 pendant un
-- seul cycle toutes les DIV_MAX + 1 periodes de 100 MHz (section 7.2).
-- Utilise trois fois dans le projet :
--   DIV_MAX = 99 999 999 : en_1hz (FSM des feux, compteurs, minuterie)
--   DIV_MAX = 999 999    : 100 Hz (anti-rebond et memoire du capteur)
--   DIV_MAX = 131 071    : environ 763 Hz (alternance des deux chiffres)
-- DIV_MAX est un generique pour pouvoir simuler avec une petite valeur.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity diviseur_horloge is
    generic (DIV_MAX : natural := 49999);
    port (
        GClock    : in  STD_LOGIC;   -- horloge globale 100 MHz
        GResetBar : in  STD_LOGIC;   -- reset global, actif a 0
        Tick      : out STD_LOGIC    -- impulsion d'un cycle a 100 MHz / (DIV_MAX + 1)
    );
end diviseur_horloge;

architecture comportemental of diviseur_horloge is
    signal compte : natural range 0 to DIV_MAX := 0;
begin

    process (GClock, GResetBar)
    begin
        if GResetBar = '0' then
            compte <= 0;
        elsif rising_edge(GClock) then
            if compte = DIV_MAX then
                compte <= 0;
            else
                compte <= compte + 1;
            end if;
        end if;
    end process;

    Tick <= '1' when compte = DIV_MAX else '0';

end comportemental;
