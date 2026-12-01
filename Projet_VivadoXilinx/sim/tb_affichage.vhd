-- Banc d'essai auto-verifiant de l'affichage decimal (AN0 = unites,
-- AN4 = dizaines). Tick est produit tous les 4 cycles.
-- Pour les 16 valeurs du compteur : BCD1 / BCD2 corrects, un seul des deux
-- chiffres AN0 / AN4 allume, les autres eteints, segments du bon chiffre
-- (SEG(6..0) = g f e d c b a, actifs a 0), alternance des deux chiffres.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_affichage is
end tb_affichage;

architecture test of tb_affichage is

    component affichage
        port (
            GClock, GResetBar, Tick : in STD_LOGIC;
            Valeur : in STD_LOGIC_VECTOR(3 downto 0);
            BCD1, BCD2 : out STD_LOGIC_VECTOR(3 downto 0);
            SEG : out STD_LOGIC_VECTOR(6 downto 0);
            AN : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    constant PERIODE : time := 10 ns;
    type table_seg is array (0 to 9) of STD_LOGIC_VECTOR(6 downto 0);
    constant SEGS : table_seg := ("1000000", "1111001", "0100100", "0110000", "0011001",
                                  "0010010", "0000010", "1111000", "0000000", "0010000");

    signal GClock, Tick : STD_LOGIC := '0';
    signal GResetBar : STD_LOGIC := '0';
    signal Valeur    : STD_LOGIC_VECTOR(3 downto 0) := "0000";
    signal BCD1, BCD2 : STD_LOGIC_VECTOR(3 downto 0);
    signal SEG       : STD_LOGIC_VECTOR(6 downto 0);
    signal AN        : STD_LOGIC_VECTOR(7 downto 0);
    signal erreurs   : integer := 0;
    signal fin_sim   : boolean := false;

begin

    UUT : affichage port map (GClock => GClock, GResetBar => GResetBar, Tick => Tick,
                              Valeur => Valeur, BCD1 => BCD1, BCD2 => BCD2, SEG => SEG, AN => AN);

    GClock <= not GClock after PERIODE / 2 when not fin_sim else '0';

    TICKS : process
        variable k : integer := 0;
    begin
        wait until rising_edge(GClock);
        k := k + 1;
        if k mod 4 = 0 then Tick <= '1'; else Tick <= '0'; end if;
        if fin_sim then wait; end if;
    end process;

    process
        variable u, d : integer;
        variable vu0, vu4 : boolean;
    begin
        wait for 25 ns;
        GResetBar <= '1';
        for v in 0 to 15 loop
            Valeur <= STD_LOGIC_VECTOR(to_unsigned(v, 4));
            u := v mod 10; d := v / 10;
            vu0 := false; vu4 := false;
            for k in 1 to 12 loop
                wait until falling_edge(GClock);
                if to_integer(unsigned(BCD1)) /= u or to_integer(unsigned(BCD2)) /= d then
                    report "ERREUR : BCD pour " & integer'image(v) severity error;
                    erreurs <= erreurs + 1;
                end if;
                if AN(7 downto 5) /= "111" or AN(3 downto 1) /= "111" or AN(0) = AN(4) then
                    report "ERREUR : anodes" severity error;
                    erreurs <= erreurs + 1;
                elsif AN(0) = '0' then
                    vu0 := true;
                    if SEG /= SEGS(u) then
                        report "ERREUR : unites de " & integer'image(v) severity error;
                        erreurs <= erreurs + 1;
                    end if;
                else
                    vu4 := true;
                    if SEG /= SEGS(d) then
                        report "ERREUR : dizaines de " & integer'image(v) severity error;
                        erreurs <= erreurs + 1;
                    end if;
                end if;
            end loop;
            if not (vu0 and vu4) then
                report "ERREUR : pas d'alternance AN0 / AN4" severity error;
                erreurs <= erreurs + 1;
            end if;
        end loop;
        report "tb_affichage termine : " & integer'image(erreurs) & " erreur(s)";
        fin_sim <= true;
        wait;
    end process;

end test;
