-- Recepteur de l'UART (section 5.3) : FSM de commande + RSR, structurel.
-- RxD (deja synchronise) est echantillonne a chaque Tick8 (8 fois par bit)
-- et chaque bit est lu en son milieu (figure 4 de l'enonce).
-- Diagramme ASM (codage one-hot), a chaque Tick8 :
--   REPOS   : si RxD = 0 -> DEPART (ct1 <- 0)
--   DEPART  : si RxD = 1 -> REPOS (faux depart) ;
--             sinon si ct1 = 3 (milieu du depart) -> DONNEES (ct1 <- 0) ;
--             sinon ct1 + 1
--   DONNEES : ct1 + 1 ; quand ct1 = 7 (milieu d'un bit) :
--               si ct2 /= 8 : Decaler (RSR <- RxD & RSR(7..1)), ct2 + 1 ;
--               si ct2 = 8  : bit d'arret -> ChargerRDR (RDR <- RSR, RDRF, OE,
--                             FE = RxD') -> REPOS
-- Equations d'etat suivant (T = Tick8, C3 : ct1 = 3, C7 : ct1 = 7, C8 : ct2 = 8) :
--   REPOS+   = REPOS.(T' + RxD) + DEPART.T.RxD + DONNEES.T.C7.C8
--   DEPART+  = REPOS.T.RxD' + DEPART.T' + DEPART.T.RxD'.C3'
--   DONNEES+ = DEPART.T.RxD'.C3 + DONNEES.(T' + C7' + C8')
-- La bascule de REPOS memorise REPOS' : apres le reset (Q = 0), REPOS = 1.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity recepteur is
    port (
        GClock     : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar  : in  STD_LOGIC;                     -- reset global, actif a 0
        Tick8      : in  STD_LOGIC;                     -- BClkx8 (8 fois par bit)
        RxD        : in  STD_LOGIC;                     -- entree serie synchronisee
        RSR        : out STD_LOGIC_VECTOR(7 downto 0);  -- octet recu
        ChargerRDR : out STD_LOGIC;                     -- RDR <- RSR (fin de trame)
        ArretFaux  : out STD_LOGIC;                     -- bit d'arret a 0 (erreur de trame)
        EtatRx     : out STD_LOGIC_VECTOR(2 downto 0)   -- DONNEES, DEPART, REPOS (simulation)
    );
end recepteur;

architecture structurel of recepteur is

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

    signal Repos, ReposB, Depart, DepartB, Donnees, DonneesB : STD_LOGIC;
    signal ReposN, nReposN, DepartN, DonneesN                : STD_LOGIC;
    signal Ct1        : STD_LOGIC_VECTOR(2 downto 0);   -- suréchantillonnage
    signal Ct2        : STD_LOGIC_VECTOR(3 downto 0);   -- bits recus
    signal C3, C7, C8 : STD_LOGIC;
    signal RAZ1, Inc1, Decaler, Charge : STD_LOGIC;
    signal R, Rb, DR  : STD_LOGIC_VECTOR(7 downto 0);

begin

    -- Compteurs et comparateurs
    CT1_CPT : compteur_n generic map (N => 3)
                         port map (GClock => GClock, GResetBar => GResetBar, RAZ => RAZ1,
                                   Inc => Inc1, Valeur => Ct1);
    CT2_CPT : compteur_n generic map (N => 4)
                         port map (GClock => GClock, GResetBar => GResetBar, RAZ => Repos,
                                   Inc => Decaler, Valeur => Ct2);
    C3 <= not Ct1(2) and Ct1(1) and Ct1(0);
    C7 <= Ct1(2) and Ct1(1) and Ct1(0);
    C8 <= Ct2(3) and not Ct2(2) and not Ct2(1) and not Ct2(0);

    -- Logique d'etat suivant (one-hot)
    ReposN   <= (Repos and (not Tick8 or RxD)) or (Depart and Tick8 and RxD)
                or (Donnees and Tick8 and C7 and C8);
    DepartN  <= (Repos and Tick8 and not RxD) or (Depart and not Tick8)
                or (Depart and Tick8 and not RxD and not C3);
    DonneesN <= (Depart and Tick8 and not RxD and C3)
                or (Donnees and (not Tick8 or not C7 or not C8));
    nReposN  <= not ReposN;

    FF_REPOS   : enARdFF_2 port map (i_resetBar => GResetBar, i_d => nReposN, i_enable => '1',
                                     i_clock => GClock, o_q => ReposB, o_qBar => Repos);
    FF_DEPART  : enARdFF_2 port map (i_resetBar => GResetBar, i_d => DepartN, i_enable => '1',
                                     i_clock => GClock, o_q => Depart, o_qBar => DepartB);
    FF_DONNEES : enARdFF_2 port map (i_resetBar => GResetBar, i_d => DonneesN, i_enable => '1',
                                     i_clock => GClock, o_q => Donnees, o_qBar => DonneesB);

    -- Commande des compteurs : ct1 a 0 au repos et au milieu du depart ;
    -- en DONNEES, il passe de 7 a 0 tout seul.
    RAZ1    <= Repos or (Depart and Tick8 and not RxD and C3);
    Inc1    <= Tick8 and ((Depart and not RxD and not C3) or Donnees);
    Decaler <= Donnees and Tick8 and C7 and not C8;
    Charge  <= Donnees and Tick8 and C7 and C8;

    -- RSR : decalage a droite, le bit recu entre a gauche (LSB recu en premier)
    DR <= RxD & R(7 downto 1);
    RSR_BITS : for i in 0 to 7 generate
        FF : enARdFF_2 port map (i_resetBar => GResetBar, i_d => DR(i), i_enable => Decaler,
                                 i_clock => GClock, o_q => R(i), o_qBar => Rb(i));
    end generate;

    RSR        <= R;
    ChargerRDR <= Charge;
    ArretFaux  <= not RxD;
    EtatRx     <= Donnees & Depart & Repos;

end structurel;
