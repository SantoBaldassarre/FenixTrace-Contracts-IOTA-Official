# Report di Deployment - TraceShackContracts-IOTA

## Data: 2026-02-24

### 1. Pacchetto Pubblicato (Package)

**Package ID**: `0xbf020d7caf885b1675b7bab973bd7d525926e3e18ba483e01bfe7725b1f7c1ea`

Questo ID è necessario per interagire con tutti i moduli (`master_factory`, `company_supply_chain`, `product_red_flag_manager`).

### 2. Oggetto Inizializzato (Shared Object)

**MasterFactory ID**: `0x91701549ffd59caf558ca3a92a8d95d8e4e71415de0b5622c526b28d2c06a4e8`

Questo è l'oggetto principale creato dalla funzione `initialize`. È un oggetto condiviso (Shared Object) che funge da punto di ingresso per la logica dell'applicazione.

### 3. Moduli Pubblicati

- `master_factory`
- `company_supply_chain`
- `product_red_flag_manager`

### 4. Upgrade Cap

**UpgradeCap ID**: `0x13a28040fdcc4a0f6c29c4568a9bbd6a508a5ebb85fbbc037ce31a8e4d6b21fc`

Conserva questo ID se desideri aggiornare il pacchetto in futuro.

### 5. Configurazione Utilizzata

- **Rete**: IOTA Testnet (<https://api.testnet.iota.cafe>)
- **Indirizzo Deployer**: `0x584dfdc57b5ca3c0db2c4c93f60f68b9a0de088752ed982890cf69b72494cc5d`

## Prossimi Passi

Per interagire con il contratto, usa il Package ID e il MasterFactory ID.
Esempio:

```bash
./iota.sh client call --package 0xbf020d7caf885b1675b7bab973bd7d525926e3e18ba483e01bfe7725b1f7c1ea --module master_factory --function <nome_funzione> --args 0x91701549ffd59caf558ca3a92a8d95d8e4e71415de0b5622c526b28d2c06a4e8 ...
```
