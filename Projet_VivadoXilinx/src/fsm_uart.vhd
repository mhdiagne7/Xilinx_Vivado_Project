-- FSM UART : simule le microcontroleur qui utilise l'UART (mode interruption),
-- structurel. Elle n'accede a l'UART que par le bus (UARTSelect, ADDR, RW,
-- DonneesEntree, DonneesSortie) et l'IRQ.
-- Diagramme ASM (codage one-hot, 7 etats) :
--   INIT       : SCCR <- 40 (RIE = 1, TIE = 0, SEL = 000 : 38 400 bauds) -> ACTIVER
--   ATTENTE    : si l'etat des feux a change (et aucun envoi en cours) -> ACTIVER ;
--                sinon si IRQ -> LIRE_SCSR ; sinon ATTENTE
--   ACTIVER    : EtatMemo <- Etat, Indice <- 0, Envoi <- 1, SCCR <- C0 (TIE = 1) -> ATTENTE
--   LIRE_SCSR  : lecture de SCSR ; si RDRF -> LIRE_RDR ;
--                sinon si TDRE et Envoi -> ECRIRE_TDR ; sinon -> ATTENTE
--   LIRE_RDR   : lecture de RDR (RDRF <- 0) ; Inverse <- Inverse' -> ATTENTE
--   ECRIRE_TDR : TDR <- caractere (EtatMemo, Indice, Inverse), Indice + 1 ;
--                si Indice = 5 (retour chariot) -> DESACTIVER, sinon -> ATTENTE
--   DESACTIVER : SCCR <- 40 (TIE = 0), Envoi <- 0 -> ATTENTE
-- Equations d'etat suivant (Chg = changement d'etat des feux, G = Chg.Envoi') :
--   ACTIVER+    = INIT + ATTENTE.G
--   LIRE_SCSR+  = ATTENTE.G'.IRQ
--   LIRE_RDR+   = LIRE_SCSR.RDRF
--   ECRIRE_TDR+ = LIRE_SCSR.RDRF'.TDRE.Envoi
--   DESACTIVER+ = ECRIRE_TDR.Dernier
--   ATTENTE+    = ATTENTE.G'.IRQ' + ACTIVER + LIRE_SCSR.RDRF'.(TDRE.Envoi)'
--                 + LIRE_RDR + ECRIRE_TDR.Dernier' + DESACTIVER
--   INIT+       = 0 (on n'y revient que par le reset)
-- La bascule de INIT memorise INIT' : apres le reset (Q = 0), INIT = 1.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity fsm_uart is
    port (
        GClock        : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar     : in  STD_LOGIC;                     -- reset global, actif a 0
        EtatFeux      : in  STD_LOGIC_VECTOR(1 downto 0);  -- information d'etat (Lab 3)
        IRQ           : in  STD_LOGIC;
        DonneesSortie : in  STD_LOGIC_VECTOR(7 downto 0);  -- lecture d'un registre
        UARTSelect    : out STD_LOGIC;
        ADDR          : out STD_LOGIC_VECTOR(1 downto 0);
        RW            : out STD_LOGIC;                     -- 1 = lecture
        DonneesEntree : out STD_LOGIC_VECTOR(7 downto 0);  -- ecriture d'un registre
        Inverse       : out STD_LOGIC;                     -- mode inverse (pour l'affichage)
        EtatFsm       : out STD_LOGIC_VECTOR(6 downto 0)   -- etats one-hot (simulation)
    );
end fsm_uart;

architecture structurel of fsm_uart is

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
    component table_messages
        port (
            Etat : in STD_LOGIC_VECTOR(1 downto 0);
            Indice : in STD_LOGIC_VECTOR(2 downto 0);
            Inverse : in STD_LOGIC;
            Caractere : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    -- Etats (one-hot) et leurs entrees D
    signal Init, InitB, Attente, AttenteB, Activer, ActiverB : STD_LOGIC;
    signal LireSCSR, LireSCSRB, LireRDR, LireRDRB : STD_LOGIC;
    signal EcrireTDR, EcrireTDRB, Desactiver, DesactiverB : STD_LOGIC;
    signal nInitN, AttenteN, ActiverN, LireSCSRN, LireRDRN, EcrireTDRN, DesactiverN : STD_LOGIC;
    -- Chemin de donnees
    signal EtatMemo, EtatMemoB : STD_LOGIC_VECTOR(1 downto 0);
    signal Envoi, EnvoiB, EnvoiN, Inv, InvB, InvN : STD_LOGIC;
    signal Indice   : STD_LOGIC_VECTOR(2 downto 0);
    signal Car      : STD_LOGIC_VECTOR(7 downto 0);
    signal Chg, G, Dernier, RDRF, TDRE, EcrireCar : STD_LOGIC;

begin

    -- Changement d'etat des feux : EtatFeux /= EtatMemo
    Chg <= (EtatFeux(1) xor EtatMemo(1)) or (EtatFeux(0) xor EtatMemo(0));
    G   <= Chg and not Envoi;
    RDRF <= DonneesSortie(6);                     -- bits de SCSR lus pendant LIRE_SCSR
    TDRE <= DonneesSortie(7);
    Dernier <= Indice(2) and not Indice(1) and Indice(0);   -- Indice = 5

    -- Logique d'etat suivant
    ActiverN    <= Init or (Attente and G);
    LireSCSRN   <= Attente and not G and IRQ;
    LireRDRN    <= LireSCSR and RDRF;
    EcrireTDRN  <= LireSCSR and not RDRF and TDRE and Envoi;
    DesactiverN <= EcrireTDR and Dernier;
    AttenteN    <= (Attente and not G and not IRQ) or Activer
                   or (LireSCSR and not RDRF and not (TDRE and Envoi))
                   or LireRDR or (EcrireTDR and not Dernier) or Desactiver;
    nInitN      <= '1';                           -- INIT' = 1 apres le premier front

    FF_INIT : enARdFF_2 port map (GResetBar, nInitN, '1', GClock, InitB, Init);
    FF_ATT  : enARdFF_2 port map (GResetBar, AttenteN, '1', GClock, Attente, AttenteB);
    FF_ACT  : enARdFF_2 port map (GResetBar, ActiverN, '1', GClock, Activer, ActiverB);
    FF_LSC  : enARdFF_2 port map (GResetBar, LireSCSRN, '1', GClock, LireSCSR, LireSCSRB);
    FF_LRD  : enARdFF_2 port map (GResetBar, LireRDRN, '1', GClock, LireRDR, LireRDRB);
    FF_ETD  : enARdFF_2 port map (GResetBar, EcrireTDRN, '1', GClock, EcrireTDR, EcrireTDRB);
    FF_DES  : enARdFF_2 port map (GResetBar, DesactiverN, '1', GClock, Desactiver, DesactiverB);

    -- Chemin de donnees : etat memorise, indicateurs Envoi et Inverse, indice
    MEMO : for i in 0 to 1 generate
        FF : enARdFF_2 port map (GResetBar, EtatFeux(i), Activer, GClock, EtatMemo(i), EtatMemoB(i));
    end generate;
    EnvoiN <= Activer or (Envoi and not Desactiver);
    FF_ENV : enARdFF_2 port map (GResetBar, EnvoiN, '1', GClock, Envoi, EnvoiB);
    InvN <= not Inv;
    FF_INV : enARdFF_2 port map (GResetBar, InvN, LireRDR, GClock, Inv, InvB);
    IND : compteur_n generic map (N => 3)
                     port map (GClock => GClock, GResetBar => GResetBar, RAZ => Activer,
                               Inc => EcrireTDR, Valeur => Indice);
    TAB : table_messages port map (Etat => EtatMemo, Indice => Indice, Inverse => Inv,
                                   Caractere => Car);

    -- Sorties du bus (Moore) :
    --   INIT, DESACTIVER : ecriture SCCR = 40    ACTIVER : ecriture SCCR = C0
    --   LIRE_SCSR : lecture adresse 01           LIRE_RDR : lecture adresse 00
    --   ECRIRE_TDR : ecriture adresse 00 (caractere)
    UARTSelect <= not Attente;
    ADDR(1)    <= Init or Activer or Desactiver;
    ADDR(0)    <= LireSCSR;
    RW         <= LireSCSR or LireRDR;
    EcrireCar  <= EcrireTDR;
    DonneesEntree(7) <= Activer or (EcrireCar and Car(7));
    DonneesEntree(6) <= Init or Activer or Desactiver or (EcrireCar and Car(6));
    BAS : for i in 0 to 5 generate
        DonneesEntree(i) <= EcrireCar and Car(i);
    end generate;

    Inverse <= Inv;
    EtatFsm <= Desactiver & EcrireTDR & LireRDR & LireSCSR & Activer & Attente & Init;

end structurel;
