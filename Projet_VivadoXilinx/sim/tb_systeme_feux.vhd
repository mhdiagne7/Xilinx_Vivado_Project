-- Banc d'essai auto-verifiant du systeme des feux adapte au projet
-- (validations d'horloge et sortie Etat). Le banc d'essai produit En1Hz
-- (une impulsion toutes les 1 us : 1 s = 1 us) et En100Hz (toutes les
-- 100 ns). MSC = 3, SSC = 2.
-- Verifie la sequence des etats et leur duree en « secondes » :
--   A (Etat 00, MS vert) tant qu'il n'y a pas de voiture ;
--   appui bref sur le capteur -> B (01) 3 s -> C (11) SSC + 1 = 3 s
--   -> D (10) 2 s -> A ; le compteur affiche 0..3 pendant le vert MS.
-- Verifie aussi que les feux one-hot correspondent a Etat.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_systeme_feux is
end tb_systeme_feux;

architecture test of tb_systeme_feux is

    component systeme_feux
        port (
            GClock, GResetBar, En1Hz, En100Hz, Capteur : in STD_LOGIC;
            MSC, SSC   : in  STD_LOGIC_VECTOR(3 downto 0);
            MSTL, SSTL : out STD_LOGIC_VECTOR(2 downto 0);
            Compteur   : out STD_LOGIC_VECTOR(3 downto 0);
            Etat       : out STD_LOGIC_VECTOR(1 downto 0)
        );
    end component;

    constant PERIODE : time := 10 ns;
    constant SECONDE : time := 1 us;

    signal GClock, En1Hz, En100Hz : STD_LOGIC := '0';
    signal GResetBar : STD_LOGIC := '0';
    signal Capteur   : STD_LOGIC := '0';
    signal MSC       : STD_LOGIC_VECTOR(3 downto 0) := "0011";
    signal SSC       : STD_LOGIC_VECTOR(3 downto 0) := "0010";
    signal MSTL, SSTL : STD_LOGIC_VECTOR(2 downto 0);
    signal Compteur  : STD_LOGIC_VECTOR(3 downto 0);
    signal Etat      : STD_LOGIC_VECTOR(1 downto 0);
    signal erreurs, err_coh : integer := 0;
    signal fin_sim   : boolean := false;

begin

    UUT : systeme_feux port map (GClock => GClock, GResetBar => GResetBar, En1Hz => En1Hz,
                                 En100Hz => En100Hz, Capteur => Capteur, MSC => MSC, SSC => SSC,
                                 MSTL => MSTL, SSTL => SSTL, Compteur => Compteur, Etat => Etat);

    GClock <= not GClock after PERIODE / 2 when not fin_sim else '0';

    -- Validations d'horloge : impulsions d'un cycle
    VALID : process
        variable k : integer := 0;
    begin
        wait until rising_edge(GClock);
        k := k + 1;
        if k mod 10 = 0 then En100Hz <= '1'; else En100Hz <= '0'; end if;
        if k mod 100 = 0 then En1Hz <= '1'; else En1Hz <= '0'; end if;
        if fin_sim then wait; end if;
    end process;

    -- Coherence feux / Etat a chaque front
    COH : process (GClock)
    begin
        if falling_edge(GClock) and GResetBar = '1' then
            if not ((Etat = "00" and MSTL = "001" and SSTL = "100") or
                    (Etat = "01" and MSTL = "010" and SSTL = "100") or
                    (Etat = "11" and MSTL = "100" and SSTL = "001") or
                    (Etat = "10" and MSTL = "100" and SSTL = "010")) then
                err_coh <= err_coh + 1;
            end if;
        end if;
    end process;

    STIM : process
        variable t0 : time;
        procedure duree(e : STD_LOGIC_VECTOR(1 downto 0); secondes : integer; nom : string) is
        begin
            t0 := now;
            wait until Etat /= e;
            if (now - t0) / SECONDE /= secondes then
                report "ERREUR : duree de l'etat " & nom & " = "
                    & integer'image((now - t0) / SECONDE) & " s" severity error;
                erreurs <= erreurs + 1;
            end if;
        end procedure;
    begin
        wait for 25 ns;
        GResetBar <= '1';
        wait for 10 * SECONDE;
        if Etat /= "00" or Compteur /= "0011" then
            report "ERREUR : sans voiture, A et compteur bloque a 3 attendus" severity error;
            erreurs <= erreurs + 1;
        end if;
        Capteur <= '1'; wait for 300 ns; Capteur <= '0';    -- appui bref
        wait until Etat = "01";
        duree("01", 3, "B (jaune MS)");
        duree("11", 3, "C (vert SS)");
        duree("10", 2, "D (jaune SS)");
        if Etat /= "00" then
            report "ERREUR : retour en A attendu" severity error;
            erreurs <= erreurs + 1;
        end if;
        wait for 2 * SECONDE;
        report "tb_systeme_feux termine : " & integer'image(erreurs + err_coh) & " erreur(s)";
        fin_sim <= true;
        wait;
    end process;

end test;
