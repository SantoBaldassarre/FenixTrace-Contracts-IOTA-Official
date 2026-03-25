# 📦 TraceShack - Supply Chain Smart Contract Suite

## 🌟 Project Overview

**TraceShack** is a comprehensive smart contract suite for blockchain-based supply chain management, designed to provide transparency, traceability, and security in corporate product management.

### 🏗️ System Architecture

The project is structured around three main contracts that work together to create a complete ecosystem:

#### 1. **MasterFactory.sol** - The System Core
- **Function**: Upgradeable factory contract that manages the entire ecosystem
- **Features**:
  - Creation and management of company contracts via proxy pattern
  - Flexible subscription system with multiple plans
  - Multi-token payment management (ETH, ERC20, pegged tokens)
  - Chainlink integration for price feeds
  - Revenue splitting system
  - Security controls and user freeze functionality

#### 2. **CompanySupplyChain.sol** - Company Management
- **Function**: Upgradeable contract for company product management
- **Features**:
  - Product registration and tracking with IPFS metadata
  - Delegate system for multi-user management
  - Subscription and expiration control
  - Unique hashes for each product to ensure integrity
  - Pause and security functions

#### 3. **ProductRedFlagManager.sol** - Reporting System
- **Function**: Contract for managing product red flag reports
- **Features**:
  - Creation of reports on existing products
  - Authorized delegate system for reporting
  - Automatic verification of product existence
  - Complete tracking of flagged product information
  - Active/inactive status management for reports

### 📁 OfficialContracts Project Structure

```
OfficialContracts/
├── Contracts/           # Source smart contracts
│   ├── MasterFactory.sol
│   ├── CompanySupplyChain.sol
│   └── ProductRedFlagManager.sol
├── ABI/                # Application Binary Interface
│   ├── MasterFactory.json
│   ├── CompanySupplyChain.json
│   └── ProductRedFlagManager.json
└── Devnet/             # Network configurations
    ├── base-sepolia.txt
    └── DogeOs-Devnet.txt
```

### 🔧 Technologies Used

- **Solidity ^0.8.20**: Smart contract programming language
- **OpenZeppelin Upgradeable**: Framework for secure upgradeable contracts
- **Chainlink Price Feeds**: Oracle for real-time price data
- **IPFS**: Decentralized storage for product metadata
- **Proxy Pattern**: Upgradeable architecture for future improvements

### 🎯 Use Cases

1. **Agricultural Companies**: Tracking from production to sale
2. **Manufacturing**: Quality control and product authenticity
3. **Retail**: Origin verification and product history
4. **Logistics**: Distribution chain monitoring
5. **Compliance**: Complete audit trail for regulations

### 🚀 Key Benefits

- ✅ **Transparency**: Every transaction is recorded on-chain
- ✅ **Immutability**: Data cannot be altered
- ✅ **Scalability**: Flexible subscription system
- ✅ **Security**: Multi-level access controls
- ✅ **Upgradability**: Possibility for future improvements
- ✅ **Interoperability**: Multi-chain and multi-token support

---

## 📋 Documentazione di Deploy e Test (Remix)

Questa guida documenta il processo completo per il deploy e il test dei contratti smart `CompanySupplyChainUpgradeable` e `MasterFactory` su Remix.

---

## 🛠️ Contratti coinvolti

### 1.** **`CompanySupplyChainUpgradeable.sol`

* Contratto logico (upgradeable)
* Gestisce prodotti e abbonamenti legati a IPFS

### 2.** **`MasterFactory.sol`

* Factory che crea proxy contratti per ogni azienda
* Gestisce i piani di abbonamento

---

## ✅ Fasi del Deploy in Remix

### 1.** ****Deploy del contratto logico**

* Apri** **`CompanySupplyChainUpgradeable.sol`
* Compila il contratto
* In "Deploy & Run Transactions" seleziona** **`CompanySupplyChainUpgradeable`
* Premi** ****Deploy**
* 🔁 Copia l’indirizzo del contratto (serve per la factory)

### 2.** ****Deploy di** **`MasterFactory`**

* Apri** **`MasterFactory.sol`
* Compila il contratto
* In "Deploy & Run Transactions" seleziona** **`MasterFactory`
* Inserisci nel costruttore l’indirizzo del contratto logico appena deployato
* Premi** ****Deploy**

---

## 🧪 Test manuale completo

### 3.** ****Crea un piano di abbonamento**

Nel contratto** **`MasterFactory`, chiama:

```solidity
createSubscriptionPlan("Basic", 100000000000000000, 2592000)
```

* `0.1 ETH` in wei = 100000000000000000
* `2592000` secondi = 30 giorni

### 4.** ****Crea un contratto proxy per l’azienda**

* Cambia account (in Remix -> seleziona un altro utente)
* Chiama:

```solidity
createCompanyContract(0)
```

* Inserisci** ****Value: 0.1** e seleziona** ****ether** come unità
* Transazione riuscita? ✔️

### 5.** ****Recupera l’indirizzo del proxy**

Nel contratto** **`MasterFactory`, chiama:

```solidity
companyContracts("<wallet-azienda>")
```

📌 Inserisci l’indirizzo dell’utente che ha chiamato** **`createCompanyContract`

---

## 🔗 Collegamento al Proxy

### 6.** ****Interagisci con il proxy tramite Remix**

1. Vai su** **`CompanySupplyChainUpgradeable`
2. Nel pannello "Deploy & Run Transactions" trova il campo** **`At Address`
3. Incolla l’indirizzo del proxy ottenuto prima
4. Premi** ****At Address**
   ✅ Ora puoi usare l’interfaccia** **`CompanySupplyChainUpgradeable` su quel proxy

---

## 🔍 Test delle funzioni

### 📌 Verifica abbonamento

```solidity
isSubscriptionActive() → true
```

### 📌 Aggiungi un prodotto

```solidity
addProduct("Uva 2025", "ipfs://QmHash1")
```

### 📌 Recupera prodotto

```solidity
getProduct(1)
```

### 📌 Aggiorna prodotto

```solidity
updateProduct(1, "ipfs://QmNewHash")
```

---

## 📤 Prossimi step consigliati

* Integrazione con frontend React/Next.js
* Upload automatico su IPFS
* Upgrade dinamico dei proxy con** **`OpenZeppelin Upgrades`
* Gestione multi-ruolo (es. operatori vs owner)
* Logging on-chain e dashboard

---

## ✅ Conclusione

Hai ora un sistema completo per:

* Creare contratti per aziende
* Gestire piani di abbonamento
* Tracciare prodotti on-chain via IPFS

Contattami per estensioni: tokenizzazione, NFT supply chain, o dashboard front-end per aziende agricole e industriali. 🚀
