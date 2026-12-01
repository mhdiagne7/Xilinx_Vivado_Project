-- Emetteur de l'UART (section 5.2) : FSM de commande + TSR, structurel.
-- Diagramme ASM (codage one-hot, une bascule par etat) :
--   REPOS : TxD = 1 ; si TDRE = 0 (un octet attend dans TDR) -> SYNCH
--   SYNCH : attend le prochain TickBit ; au tick : Charger (TSR <- TDR & '0',
--           compteur de bits <- 0, TDRE <- 1) -> ENVOI
--   ENVOI : TxD = TSR(0) ; a chaque TickBit : si compteur /= 9, Decaler
--           (TSR <- '1' & TSR(8..1), compteur + 1) ; si compteur = 9 -> REPOS
-- Le TSR de 9 bits fait sortir le bit de depart, puis d0..d7 (LSB en
-- premier) ; les 1 qui entrent a gauche forment le bit d'arret.
-- Equations d'etat suivant (Fin9 = compteur = 9) :
--   REPOS+ = REPOS.TDRE + ENVOI.TickBit.Fin9
--   SYNCH+ = REPOS.TDRE' + SYNCH.TickBit'
--   ENVOI+ = SYNCH.TickBit + ENVOI.(TickBit' + Fin9')
-- La bascule de REPOS memorise REPOS' : apres le reset (Q = 0), REPOS = 1.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity emetteur is
    port (
        GClock    : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar : in  STD_LOGIC;                     -- reset global, actif a 0
        TickBit   : in  STD_LOGIC;                     -- BClk (une fois par bit)
        TDR       : in  STD_LOGIC_VECTOR(7 downto 0);  -- octet a envoyer
        TDRE      : in  STD_LOGIC;                     -- 1 = TDR vide
        Charger   : out STD_LOGIC;                     -- TSR <- TDR (remet TDRE a 1)
        TxD       : out STD_LOGIC;                     -- sortie serie
        EtatTx    : out STD_LOGIC_VECTOR(2 downto 0)   -- ENVOI, SYNCH, REPOS (simulation)
    );
end emetteur;

architecture structurel of emetteur is

    component enARdFF_2
        port (
            i_resetBar  : in  STD_LOGIC;
            i_d         : in  STD_LOGIC;
            i_enable    : in  STD_LOGIC;
            i_clock     : in  STD_LOGIC;
            o_q, o_qBar : out STD_LOGIC
        );
    end component;

    component compteur_n
        generic (N : positive);
        port (
            GClock, GResetBar, RAZ, Inc : in STD_LOGIC;
            Valeur : out STD_LOGIC_VECTOR(N - 1 downto 0)
        );
    end component;

    signal Repos, ReposB, Synch, SynchB, Envoi, EnvoiB : STD_LOGIC;
    signal ReposN, SynchN, EnvoiN, nReposN             : STD_LOGIC;
    signal Charge, Decaler, Fin9                       : STD_LOGIC;
    signal Bits                                        : STD_LOGIC_VECTOR(3 downto 0);
    signal TSR, TSRb, DTSR                             : STD_LOGIC_VECTOR(8 downto 0);
    signal ValideTSR                                   : STD_LOGIC;

begin

    -- Compteur de bits et comparateur (compteur = 9)
    CPT : compteur_n generic map (N => 4)
                     port map (GClock => GClock, GResetBar => GResetBar, RAZ => Charge,
                               Inc => Decaler, Valeur => Bits);
    Fin9 <= Bits(3) and not Bits(2) and not Bits(1) and Bits(0);

    -- Logique d'etat suivant (one-hot)
    ReposN  <= (Repos and TDRE) or (Envoi and TickBit and Fin9);
    SynchN  <= (Repos and not TDRE) or (Synch and not TickBit);
    EnvoiN  <= (Synch and TickBit) or (Envoi and (not TickBit or not Fin9));
    nReposN <= not ReposN;

    FF_REPOS : enARdFF_2 port map (i_resetBar => GResetBar, i_d => nReposN, i_enable => '1',
                                   i_clock => GClock, o_q => ReposB, o_qBar => Repos);
    FF_SYNCH : enARdFF_2 port map (i_resetBar => GResetBar, i_d => SynchN, i_enable => '1',
                                   i_clock => GClock, o_q => Synch, o_qBar => SynchB);
    FF_ENVOI : enARdFF_2 port map (i_resetBar => GResetBar, i_d => EnvoiN, i_enable => '1',
                                   i_clock => GClock, o_q => Envoi, o_qBar => EnvoiB);

    -- Sorties de commande
    Charge  <= Synch and TickBit;
    Decaler <= Envoi and TickBit and not Fin9;
    Charger <= Charge;

    -- TSR : chargement (TDR & depart) ou decalage a droite (un 1 entre a gauche)
    ValideTSR <= Charge or Decaler;
    TSR_BITS : for i in 0 to 8 generate
        BAS : if i = 0 generate
            DTSR(0) <= (Charge and '0') or (Decaler and TSR(1));
        end generate;
        MILIEU : if i > 0 and i < 8 generate
            DTSR(i) <= (Charge and TDR(i - 1)) or (Decaler and TSR(i + 1));
        end generate;
        HAUT : if i = 8 generate
            DTSR(8) <= (Charge and TDR(7)) or Decaler;
        end generate;
        FF : enARdFF_2 port map (i_resetBar => GResetBar, i_d => DTSR(i), i_enable => ValideTSR,
                                 i_clock => GClock, o_q => TSR(i), o_qBar => TSRb(i));
    end generate;

    -- Sortie serie : 1 au repos et pendant SYNCH, TSR(0) pendant l'envoi
    TxD <= TSR(0) or not Envoi;

    EtatTx <= Envoi & Synch & Repos;

end structurel;
