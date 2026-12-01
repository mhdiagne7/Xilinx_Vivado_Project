-- Banc d'essai auto-verifiant du generateur de baud et de l'emetteur.
-- 1) Generateur de baud : pour les 8 valeurs de SEL, la periode de Tick8 vaut
--    2 x div cycles (tableau 2) et TickBit tombe un Tick8 sur huit.
-- 2) Emetteur (SEL = 000, 38 400 bauds) : le banc d'essai joue le role des
--    registres (TDR, TDRE) et envoie 4 octets a la suite ('U' = 55, 'M' = 4D,
--    retour chariot = 0D, A5). Un recepteur de reference lit TxD au milieu de
--    chaque bit et verifie : depart = 0, les 8 bits LSB en premier, arret = 1,
--    duree d'un bit = 8 x 326 = 2608 cycles ; TxD reste a 1 au repos.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_emetteur is
end tb_emetteur;

architecture test of tb_emetteur is

    component generateur_baud
        port (
            GClock, GResetBar : in STD_LOGIC;
            SEL : in STD_LOGIC_VECTOR(2 downto 0);
            Tick8, TickBit : out STD_LOGIC
        );
    end component;
    component emetteur
        port (
            GClock, GResetBar, TickBit : in STD_LOGIC;
            TDR : in STD_LOGIC_VECTOR(7 downto 0);
            TDRE : in STD_LOGIC;
            Charger, TxD : out STD_LOGIC;
            EtatTx : out STD_LOGIC_VECTOR(2 downto 0)
        );
    end component;

    constant PERIODE : time := 10 ns;
    type tab_div is array (0 to 7) of integer;
    constant DIVS : tab_div := (163, 325, 651, 1302, 2604, 5208, 10417, 20833);
    type tab_oct is array (0 to 3) of STD_LOGIC_VECTOR(7 downto 0);
    constant OCTETS : tab_oct := (x"55", x"4D", x"0D", x"A5");

    signal GClock    : STD_LOGIC := '0';
    signal GResetBar : STD_LOGIC := '0';
    signal SEL       : STD_LOGIC_VECTOR(2 downto 0) := "000";
    signal Tick8, TickBit, Charger, TxD : STD_LOGIC;
    signal TDR       : STD_LOGIC_VECTOR(7 downto 0) := x"00";
    signal TDRE      : STD_LOGIC := '1';
    signal Ecrire    : STD_LOGIC := '0';     -- ecriture dans TDR (1 cycle)
    signal EtatTx    : STD_LOGIC_VECTOR(2 downto 0);
    signal phase_tx  : boolean := false;
    signal erreurs, err_rx, nb_recus : integer := 0;
    signal fin_sim   : boolean := false;

begin

    BAUD : generateur_baud port map (GClock => GClock, GResetBar => GResetBar, SEL => SEL,
                                     Tick8 => Tick8, TickBit => TickBit);
    TX   : emetteur port map (GClock => GClock, GResetBar => GResetBar, TickBit => TickBit,
                              TDR => TDR, TDRE => TDRE, Charger => Charger, TxD => TxD,
                              EtatTx => EtatTx);

    GClock <= not GClock after PERIODE / 2 when not fin_sim else '0';

    -- Registre TDRE simule : mis a 0 par une ecriture dans TDR, remis a 1
    -- quand l'emetteur charge le TSR
    process (GClock)
    begin
        if rising_edge(GClock) then
            if Charger = '1' then
                TDRE <= '1';
            elsif Ecrire = '1' then
                TDRE <= '0';
            end if;
        end if;
    end process;

    -- Recepteur de reference : lit TxD au milieu de chaque bit (1304 cycles)
    REF : process
        variable oct : STD_LOGIC_VECTOR(7 downto 0);
        variable t0  : time;
    begin
        wait until phase_tx;
        for k in OCTETS'range loop
            wait until falling_edge(TxD);
            t0 := now;
            wait for 1304 * PERIODE;
            if TxD /= '0' then
                report "ERREUR : bit de depart" severity error; err_rx <= err_rx + 1;
            end if;
            for i in 0 to 7 loop
                wait for 2608 * PERIODE;
                oct(i) := TxD;
            end loop;
            wait for 2608 * PERIODE;
            if TxD /= '1' then
                report "ERREUR : bit d'arret" severity error; err_rx <= err_rx + 1;
            end if;
            if oct /= OCTETS(k) then
                report "ERREUR : octet " & integer'image(k) & " mal transmis" severity error;
                err_rx <= err_rx + 1;
            end if;
            nb_recus <= nb_recus + 1;
        end loop;
        wait;
    end process;

    STIM : process
        variable t_prec : time;
        variable n8     : integer;
    begin
        wait for 25 ns;
        GResetBar <= '1';
        -- 1) Periodes du generateur de baud
        for s in 0 to 7 loop
            SEL <= STD_LOGIC_VECTOR(to_unsigned(s, 3));
            GResetBar <= '0'; wait for 20 ns; GResetBar <= '1';
            wait until rising_edge(GClock) and Tick8 = '1';
            t_prec := now;
            wait until rising_edge(GClock) and Tick8 = '1';
            if now - t_prec /= 2 * DIVS(s) * PERIODE then
                report "ERREUR : periode de Tick8 pour SEL = " & integer'image(s) severity error;
                erreurs <= erreurs + 1;
            end if;
        end loop;
        -- TickBit = un Tick8 sur huit (SEL = 000)
        SEL <= "000";
        GResetBar <= '0'; wait for 20 ns; GResetBar <= '1';
        wait until rising_edge(GClock) and TickBit = '1';
        n8 := 0;
        loop
            wait until rising_edge(GClock) and Tick8 = '1';
            n8 := n8 + 1;
            exit when TickBit = '1';
        end loop;
        if n8 /= 8 then
            report "ERREUR : TickBit n'est pas un Tick8 sur 8" severity error;
            erreurs <= erreurs + 1;
        end if;

        -- 2) Emetteur : 4 octets ; le suivant est ecrit des que TDRE = 1
        wait for 100 us;
        if TxD /= '1' then
            report "ERREUR : TxD pas a 1 au repos" severity error; erreurs <= erreurs + 1;
        end if;
        phase_tx <= true;
        for k in OCTETS'range loop
            wait until rising_edge(GClock) and TDRE = '1';
            TDR <= OCTETS(k);
            Ecrire <= '1';                     -- ecriture dans TDR
            wait until rising_edge(GClock);
            Ecrire <= '0';
        end loop;
        wait until nb_recus = 4 for 2 ms;
        wait for 50 us;
        if TxD /= '1' then
            report "ERREUR : TxD pas revenu a 1" severity error; erreurs <= erreurs + 1;
        end if;
        if nb_recus /= 4 then
            report "ERREUR : octets manquants" severity error; erreurs <= erreurs + 1;
        end if;
        report "tb_emetteur termine : " & integer'image(erreurs + err_rx) & " erreur(s)";
        fin_sim <= true;
        wait;
    end process;

end test;
