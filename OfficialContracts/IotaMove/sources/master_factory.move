module trace_shack::master_factory {
    use iota::clock;
    use iota::coin;
    use iota::dynamic_field;
    use iota::event;
    use iota::object::{Self, ID, UID};
    use iota::transfer;
    use iota::tx_context;
    use iota::tx_context::TxContext;
    use std::option;
    use std::string;
    use std::type_name;
    use std::vector;
    use trace_shack::company_supply_chain;

    struct SubscriptionPlan has store, drop {
        name: string::String,
        price_in_iota: u64,
        duration: u64,
        active: bool,
    }

    struct CompanyRecord has store, drop {
        company_id: ID,
        subscriber: address,
        company_name: string::String,
        plan_id: u64,
        expiry: u64,
    }

    struct SubscriberCompany has store, drop {
        subscriber: address,
        company_id: ID,
        company_index: u64,
    }

    struct UserFreeze has store, drop {
        user: address,
        frozen: bool,
    }

    struct TokenConfig has store, drop {
        type_name: vector<u8>,
        accepted: bool,
        pegged: bool,
        usd_price: u64,
        decimals: u8,
    }

    struct MasterFactory has key, store {
        id: UID,
        owner: address,
        admin_receiver: address,
        paused: bool,
        next_plan_id: u64,
        plans: vector<SubscriptionPlan>,
        companies: vector<CompanyRecord>,
        subscriber_companies: vector<SubscriberCompany>,
        frozen_users: vector<UserFreeze>,
        token_configs: vector<TokenConfig>,
        split_recipients: vector<address>,
        split_bps: vector<u64>,
        split_enabled: bool,
        iota_usd_price: u64,
    }

    struct AdminDelegatesKey has copy, drop, store {}

    struct AdminDelegate has store, drop, copy {
        addr: address,
        name: string::String,
        enabled: bool,
    }

    struct PlanCreated has copy, drop, store {
        plan_id: u64,
        name: string::String,
        price_in_iota: u64,
        duration: u64,
    }

    struct PlanUpdated has copy, drop, store {
        plan_id: u64,
        name: string::String,
        price_in_iota: u64,
        duration: u64,
        active: bool,
    }

    struct SubscriptionPurchased has copy, drop, store {
        subscriber: address,
        plan_id: u64,
        company_id: ID,
        company_name: string::String,
    }

    struct SubscriptionRenewed has copy, drop, store {
        subscriber: address,
        new_expiry: u64,
    }

    struct CustomContractCreated has copy, drop, store {
        subscriber: address,
        company_id: ID,
        expiry: u64,
        company_name: string::String,
    }

    struct AdminReceiverChanged has copy, drop, store {
        old_receiver: address,
        new_receiver: address,
    }

    struct UserFrozen has copy, drop, store {
        user: address,
        frozen: bool,
    }

    struct CompanyRemoved has copy, drop, store {
        user: address,
        company_id: ID,
    }

    struct SubscriptionDeactivated has copy, drop, store {
        subscriber: address,
        company_id: ID,
    }

    struct AdminDelegateChanged has copy, drop, store {
        delegate: address,
        name: string::String,
        enabled: bool,
    }

    struct AdminDelegateRemoved has copy, drop, store {
        delegate: address,
    }

    const E_NOT_OWNER: u64 = 1;
    const E_INVALID_PLAN: u64 = 2;
    const E_INACTIVE_PLAN: u64 = 3;
    const E_NOT_ACCEPTED: u64 = 4;
    const E_NOT_PEGGED: u64 = 5;
    const E_ALREADY_HAS_COMPANY: u64 = 6;
    const E_NO_COMPANY: u64 = 7;
    const E_SUBSCRIPTION_ACTIVE: u64 = 8;
    const E_SPLIT_INVALID: u64 = 9;
    const E_FROZEN: u64 = 10;
    const E_PRICE_NOT_SET: u64 = 11;
    const E_INVALID_DURATION: u64 = 12;
    const E_BAD_PAYMENT: u64 = 13;
    const E_PAUSED: u64 = 14;
    const E_NOT_SUPER_OWNER: u64 = 15;
    const E_DELEGATE_EXISTS: u64 = 16;
    const E_DELEGATE_NOT_FOUND: u64 = 17;

    const CONTRACT_OWNER: address = @0xfabd5abe25831dd17bc4963834c50156c0b5f809cf3d5172c09ff8f7781250b5;
    const ADMIN_ADDRESS: address = @0x584dfdc57b5ca3c0db2c4c93f60f68b9a0de088752ed982890cf69b72494cc5d;

    public entry fun initialize(ctx: &mut TxContext) {
        let factory = create_master_factory(ADMIN_ADDRESS, ctx);
        transfer::public_share_object(factory);
    }

    public fun create_master_factory(admin_receiver: address, ctx: &mut TxContext): MasterFactory {
        let owner = CONTRACT_OWNER;
        MasterFactory {
            id: object::new(ctx),
            owner,
            admin_receiver,
            paused: false,
            next_plan_id: 0,
            plans: vector::empty(),
            companies: vector::empty(),
            subscriber_companies: vector::empty(),
            frozen_users: vector::empty(),
            token_configs: vector::empty(),
            split_recipients: vector::empty(),
            split_bps: vector::empty(),
            split_enabled: false,
            iota_usd_price: 0,
        }
    }

    public fun set_iota_usd_price(factory: &mut MasterFactory, price: u64, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        factory.iota_usd_price = price;
    }
    public fun set_token_accepted<T>(factory: &mut MasterFactory, accepted: bool, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        let type_key = type_key<T>();
        let cfg = get_or_create_token_config_mut(factory, type_key);
        cfg.accepted = accepted;
    }

    public fun set_pegged_token<T>(factory: &mut MasterFactory, pegged: bool, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        let type_key = type_key<T>();
        let cfg = get_or_create_token_config_mut(factory, type_key);
        cfg.pegged = pegged;
    }

    public fun set_token_usd_price<T>(factory: &mut MasterFactory, price: u64, decimals: u8, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        let type_key = type_key<T>();
        let cfg = get_or_create_token_config_mut(factory, type_key);
        cfg.usd_price = price;
        cfg.decimals = decimals;
    }

    public fun configure_split(factory: &mut MasterFactory, recipients: vector<address>, bps: vector<u64>, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        let len = vector::length(&recipients);
        assert!(len == vector::length(&bps) && len > 0, E_SPLIT_INVALID);
        let total = 0;
        let i = 0;
        while (i < len) {
            total = total + *vector::borrow(&bps, i);
            i = i + 1;
        };
        assert!(total == 10000, E_SPLIT_INVALID);
        factory.split_recipients = recipients;
        factory.split_bps = bps;
        factory.split_enabled = true;
    }

    public fun set_admin_receiver(factory: &mut MasterFactory, new_receiver: address, ctx: &mut TxContext) {
        assert_super_owner(factory, ctx);
        let old_receiver = factory.admin_receiver;
        factory.admin_receiver = new_receiver;
        event::emit(AdminReceiverChanged { old_receiver, new_receiver });
    }

    public fun pause(factory: &mut MasterFactory, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        factory.paused = true;
    }

    public fun unpause(factory: &mut MasterFactory, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        factory.paused = false;
    }

    public fun freeze_user(factory: &mut MasterFactory, user: address, frozen: bool, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        let idx_opt = find_user_index(&factory.frozen_users, user);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let entry = vector::borrow_mut(&mut factory.frozen_users, idx);
            entry.frozen = frozen;
        } else {
            vector::push_back(&mut factory.frozen_users, UserFreeze { user, frozen });
        };
        event::emit(UserFrozen { user, frozen });
    }

    public fun add_subscription_plan(factory: &mut MasterFactory, name: string::String, price_in_iota: u64, duration: u64, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        let plan_id = factory.next_plan_id;
        vector::push_back(&mut factory.plans, SubscriptionPlan { name: clone_string(&name), price_in_iota, duration, active: true });
        factory.next_plan_id = plan_id + 1;
        event::emit(PlanCreated { plan_id, name, price_in_iota, duration });
    }

    public fun update_subscription_plan(factory: &mut MasterFactory, plan_id: u64, name: string::String, price_in_iota: u64, duration: u64, active: bool, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        assert!(plan_id < vector::length(&factory.plans), E_INVALID_PLAN);
        let plan = vector::borrow_mut(&mut factory.plans, plan_id);
        plan.name = clone_string(&name);
        plan.price_in_iota = price_in_iota;
        plan.duration = duration;
        plan.active = active;
        event::emit(PlanUpdated { plan_id, name, price_in_iota, duration, active });
    }

    public fun purchase_with_coin<T>(
        factory: &mut MasterFactory,
        payment: coin::Coin<T>,
        plan_id: u64,
        company_name: string::String,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ): ID {
        assert!(!factory.paused, E_PAUSED);
        let sender = tx_context::sender(ctx);
        assert!(!is_frozen(factory, sender), E_FROZEN);
        assert!(plan_id < vector::length(&factory.plans), E_INVALID_PLAN);
        let plan = vector::borrow(&factory.plans, plan_id);
        let plan_price = plan.price_in_iota;
        assert!(plan.active, E_INACTIVE_PLAN);
        let cfg = get_token_config(factory, type_key<T>());
        assert!(cfg.accepted, E_NOT_ACCEPTED);
        let required = get_token_amount_for_iota_price_internal(factory, plan_price, &cfg);
        let paid = coin::value(&payment);
        assert!(paid == required, E_BAD_PAYMENT);
        distribute_coin(factory, payment, ctx);
        create_new_company(factory, sender, plan_id, plan.duration, company_name, clock, ctx)
    }

    public fun purchase_with_pegged_token<T>(
        factory: &mut MasterFactory,
        payment: coin::Coin<T>,
        plan_id: u64,
        company_name: string::String,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ): ID {
        assert!(!factory.paused, E_PAUSED);
        let sender = tx_context::sender(ctx);
        assert!(!is_frozen(factory, sender), E_FROZEN);
        assert!(plan_id < vector::length(&factory.plans), E_INVALID_PLAN);
        let plan = vector::borrow(&factory.plans, plan_id);
        assert!(plan.active, E_INACTIVE_PLAN);
        let cfg = get_token_config(factory, type_key<T>());
        assert!(cfg.pegged, E_NOT_PEGGED);
        let paid = coin::value(&payment);
        assert!(paid == plan.price_in_iota, E_BAD_PAYMENT);
        distribute_coin(factory, payment, ctx);
        create_new_company(factory, sender, plan_id, plan.duration, company_name, clock, ctx)
    }

    public fun renew_with_coin<T>(
        factory: &mut MasterFactory,
        company: &mut company_supply_chain::Company,
        payment: coin::Coin<T>,
        plan_id: u64,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ) {
        assert!(!factory.paused, E_PAUSED);
        let sender = tx_context::sender(ctx);
        assert!(!is_frozen(factory, sender), E_FROZEN);
        assert!(plan_id < vector::length(&factory.plans), E_INVALID_PLAN);
        let plan = vector::borrow(&factory.plans, plan_id);
        let plan_duration = plan.duration;
        let plan_price = plan.price_in_iota;
        assert!(plan.active, E_INACTIVE_PLAN);
        let cfg = get_token_config(factory, type_key<T>());
        assert!(cfg.accepted, E_NOT_ACCEPTED);
        let required = get_token_amount_for_iota_price_internal(factory, plan_price, &cfg);
        let paid = coin::value(&payment);
        assert!(paid == required, E_BAD_PAYMENT);
        distribute_coin(factory, payment, ctx);
        let now = clock::timestamp_ms(clock) / 1000;
        let company_id = object::id(company);
        let rec_idx_opt = find_company_index(factory, company_id);
        assert!(option::is_some(&rec_idx_opt), E_NO_COMPANY);
        let rec_idx_opt_mut = rec_idx_opt;
        let rec_idx = option::extract(&mut rec_idx_opt_mut);
        let current_expiry = vector::borrow(&factory.companies, rec_idx).expiry;
        assert!(now >= current_expiry, E_SUBSCRIPTION_ACTIVE);
        company_supply_chain::extend_subscription(company, object::id(factory), plan_duration);
        update_company_expiry(factory, company_id, plan_duration);
        let new_expiry = current_expiry + plan_duration;
        event::emit(SubscriptionRenewed { subscriber: sender, new_expiry });
    }

    public fun create_custom_company(
        factory: &mut MasterFactory,
        subscriber: address,
        company_name: string::String,
        custom_duration: u64,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ): ID {
        assert_owner(factory, ctx);
        assert!(custom_duration > 0, E_INVALID_DURATION);
        let now = clock::timestamp_ms(clock) / 1000;
        let expiry = now + custom_duration;
        create_custom_company_internal(factory, subscriber, company_name, expiry, ctx)
    }

    public fun add_admin_delegate(factory: &mut MasterFactory, delegate: address, name: string::String, ctx: &mut TxContext) {
        assert_super_owner(factory, ctx);
        assert!(delegate != @0x0, E_INVALID_PLAN);
        assert!(string::length(&name) > 0, E_SPLIT_INVALID);
        if (!dynamic_field::exists_<AdminDelegatesKey>(&factory.id, AdminDelegatesKey {})) {
            dynamic_field::add(&mut factory.id, AdminDelegatesKey {}, vector::empty<AdminDelegate>());
        };
        let delegates = dynamic_field::borrow_mut<AdminDelegatesKey, vector<AdminDelegate>>(&mut factory.id, AdminDelegatesKey {});
        let idx_opt = find_admin_delegate_index(delegates, delegate);
        assert!(!option::is_some(&idx_opt), E_DELEGATE_EXISTS);
        vector::push_back(delegates, AdminDelegate { addr: delegate, name: clone_string(&name), enabled: true });
        event::emit(AdminDelegateChanged { delegate, name, enabled: true });
    }

    public fun set_admin_delegate_status(factory: &mut MasterFactory, delegate: address, enabled: bool, ctx: &mut TxContext) {
        assert_super_owner(factory, ctx);
        assert!(dynamic_field::exists_<AdminDelegatesKey>(&factory.id, AdminDelegatesKey {}), E_DELEGATE_NOT_FOUND);
        let delegates = dynamic_field::borrow_mut<AdminDelegatesKey, vector<AdminDelegate>>(&mut factory.id, AdminDelegatesKey {});
        let idx_opt = find_admin_delegate_index(delegates, delegate);
        assert!(option::is_some(&idx_opt), E_DELEGATE_NOT_FOUND);
        let idx_opt_mut = idx_opt;
        let idx = option::extract(&mut idx_opt_mut);
        let d = vector::borrow_mut(delegates, idx);
        d.enabled = enabled;
        event::emit(AdminDelegateChanged { delegate, name: clone_string(&d.name), enabled });
    }

    public fun remove_admin_delegate(factory: &mut MasterFactory, delegate: address, ctx: &mut TxContext) {
        assert_super_owner(factory, ctx);
        assert!(dynamic_field::exists_<AdminDelegatesKey>(&factory.id, AdminDelegatesKey {}), E_DELEGATE_NOT_FOUND);
        let delegates = dynamic_field::borrow_mut<AdminDelegatesKey, vector<AdminDelegate>>(&mut factory.id, AdminDelegatesKey {});
        let idx_opt = find_admin_delegate_index(delegates, delegate);
        assert!(option::is_some(&idx_opt), E_DELEGATE_NOT_FOUND);
        let idx_opt_mut = idx_opt;
        let idx = option::extract(&mut idx_opt_mut);
        vector::swap_remove(delegates, idx);
        event::emit(AdminDelegateRemoved { delegate });
    }

    public fun get_admin_delegates(factory: &MasterFactory): (vector<address>, vector<string::String>, vector<bool>) {
        if (!dynamic_field::exists_<AdminDelegatesKey>(&factory.id, AdminDelegatesKey {})) {
            return (vector::empty(), vector::empty(), vector::empty())
        };
        let delegates = dynamic_field::borrow<AdminDelegatesKey, vector<AdminDelegate>>(&factory.id, AdminDelegatesKey {});
        let addrs = vector::empty();
        let names = vector::empty();
        let statuses = vector::empty();
        let len = vector::length(delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(delegates, i);
            vector::push_back(&mut addrs, d.addr);
            vector::push_back(&mut names, clone_string(&d.name));
            vector::push_back(&mut statuses, d.enabled);
            i = i + 1;
        };
        (addrs, names, statuses)
    }

    public fun share_company(company: company_supply_chain::Company) {
        transfer::public_share_object(company);
    }

    public fun renew_custom_company(
        factory: &mut MasterFactory,
        company: &mut company_supply_chain::Company,
        subscriber: address,
        custom_duration: u64,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ) {
        assert_owner(factory, ctx);
        assert!(custom_duration > 0, E_INVALID_DURATION);
        let now = clock::timestamp_ms(clock) / 1000;
        let new_expiry = now + custom_duration;
        let company_id = object::id(company);
        let rec_idx_opt = find_company_index(factory, company_id);
        assert!(option::is_some(&rec_idx_opt), E_NO_COMPANY);
        let rec_idx_opt_mut = rec_idx_opt;
        let rec_idx = option::extract(&mut rec_idx_opt_mut);
        let rec = vector::borrow(&factory.companies, rec_idx);
        let rec_expiry = rec.expiry;
        assert!(new_expiry > rec_expiry, E_INVALID_DURATION);
        let extra = new_expiry - rec_expiry;
        company_supply_chain::extend_subscription(company, object::id(factory), extra);
        update_company_expiry(factory, company_id, extra);
        event::emit(SubscriptionRenewed { subscriber, new_expiry: rec_expiry + extra });
    }

    public fun deactivate_subscription(
        factory: &mut MasterFactory,
        company: &mut company_supply_chain::Company,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ) {
        assert_owner(factory, ctx);
        let company_id = object::id(company);
        let rec_idx_opt = find_company_index(factory, company_id);
        assert!(option::is_some(&rec_idx_opt), E_NO_COMPANY);
        let rec_idx_opt_mut = rec_idx_opt;
        let rec_idx = option::extract(&mut rec_idx_opt_mut);
        let now = clock::timestamp_ms(clock) / 1000;
        company_supply_chain::set_expiry_date(company, object::id(factory), now + 1, clock);
        update_company_set_expiry(factory, company_id, now + 1);
        let rec = vector::borrow(&factory.companies, rec_idx);
        event::emit(SubscriptionDeactivated { subscriber: rec.subscriber, company_id });
    }

    public fun remove_company_of_frozen_user(factory: &mut MasterFactory, user: address, ctx: &mut TxContext) {
        assert_owner(factory, ctx);
        assert!(is_frozen(factory, user), E_FROZEN);
        let idx_opt = find_subscriber_company_index(&factory.subscriber_companies, user);
        assert!(option::is_some(&idx_opt), E_NO_COMPANY);
        let idx_opt_mut = idx_opt;
        let idx = option::extract(&mut idx_opt_mut);
        let record = vector::borrow(&factory.subscriber_companies, idx);
        event::emit(CompanyRemoved { user, company_id: record.company_id });
        remove_company_records(factory, record.company_id, user);
    }

    public fun get_all_companies(factory: &MasterFactory): vector<CompanyRecord> {
        clone_company_records(&factory.companies)
    }

    public fun get_all_plans(factory: &MasterFactory): vector<SubscriptionPlan> {
        clone_plans(&factory.plans)
    }

    public fun get_token_amount_for_iota_price<T>(factory: &MasterFactory, iota_amount: u64): u64 {
        let cfg = get_token_config(factory, type_key<T>());
        get_token_amount_for_iota_price_internal(factory, iota_amount, &cfg)
    }

    fun create_new_company(
        factory: &mut MasterFactory,
        subscriber: address,
        plan_id: u64,
        duration: u64,
        company_name: string::String,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ): ID {
        let existing = find_subscriber_company_index(&factory.subscriber_companies, subscriber);
        assert!(!option::is_some(&existing), E_ALREADY_HAS_COMPANY);
        let now = clock::timestamp_ms(clock) / 1000;
        let expiry = now + duration;
        let company = company_supply_chain::new_company(object::id(factory), subscriber, plan_id, expiry, clone_string(&company_name), ctx);
        let company_id = object::id(&company);
        vector::push_back(&mut factory.companies, CompanyRecord {
            company_id,
            subscriber,
            company_name: clone_string(&company_name),
            plan_id,
            expiry,
        });
        let company_index = vector::length(&factory.companies) - 1;
        vector::push_back(&mut factory.subscriber_companies, SubscriberCompany { subscriber, company_id, company_index });
        company_supply_chain::set_initial_delegate(&mut company, subscriber);
        event::emit(SubscriptionPurchased { subscriber, plan_id, company_id, company_name });
        transfer::public_share_object(company);
        company_id
    }

    fun create_custom_company_internal(
        factory: &mut MasterFactory,
        subscriber: address,
        company_name: string::String,
        expiry: u64,
        ctx: &mut TxContext
    ): ID {
        let existing = find_subscriber_company_index(&factory.subscriber_companies, subscriber);
        assert!(!option::is_some(&existing), E_ALREADY_HAS_COMPANY);
        let company = company_supply_chain::new_company(object::id(factory), subscriber, 0, expiry, clone_string(&company_name), ctx);
        let company_id = object::id(&company);
        vector::push_back(&mut factory.companies, CompanyRecord {
            company_id,
            subscriber,
            company_name: clone_string(&company_name),
            plan_id: 0,
            expiry,
        });
        let company_index = vector::length(&factory.companies) - 1;
        vector::push_back(&mut factory.subscriber_companies, SubscriberCompany { subscriber, company_id, company_index });
        company_supply_chain::set_initial_delegate(&mut company, subscriber);
        event::emit(CustomContractCreated { subscriber, company_id, expiry, company_name });
        transfer::public_share_object(company);
        company_id
    }

    fun update_company_expiry(factory: &mut MasterFactory, company_id: ID, extra: u64) {
        let idx_opt = find_company_index(factory, company_id);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let rec = vector::borrow_mut(&mut factory.companies, idx);
            rec.expiry = rec.expiry + extra;
        }
    }

    fun update_company_set_expiry(factory: &mut MasterFactory, company_id: ID, new_expiry: u64) {
        let idx_opt = find_company_index(factory, company_id);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let rec = vector::borrow_mut(&mut factory.companies, idx);
            rec.expiry = new_expiry;
        }
    }

    fun remove_company_records(factory: &mut MasterFactory, company_id: ID, subscriber: address) {
        let len = vector::length(&factory.companies);
        let i = 0;
        while (i < len) {
            if (vector::borrow(&factory.companies, i).company_id == company_id) {
                vector::swap_remove(&mut factory.companies, i);
                break
            };
            i = i + 1;
        };
        let len2 = vector::length(&factory.subscriber_companies);
        let j = 0;
        while (j < len2) {
            if (vector::borrow(&factory.subscriber_companies, j).subscriber == subscriber) {
                vector::swap_remove(&mut factory.subscriber_companies, j);
                break
            };
            j = j + 1;
        };
    }

    fun get_token_amount_for_iota_price_internal(factory: &MasterFactory, iota_amount: u64, cfg: &TokenConfig): u64 {
        assert!(factory.iota_usd_price > 0, E_PRICE_NOT_SET);
        assert!(cfg.usd_price > 0, E_PRICE_NOT_SET);
        let usd = (factory.iota_usd_price * iota_amount) / 100000000;
        let scale = pow10(cfg.decimals);
        (usd * scale) / cfg.usd_price
    }

    fun distribute_coin<T>(factory: &MasterFactory, payment: coin::Coin<T>, ctx: &mut TxContext) {
        if (!factory.split_enabled) {
            transfer::public_transfer(payment, factory.admin_receiver);
            return ()
        };
        let total = coin::value(&payment);
        let remaining = payment;
        let i = 0;
        let len = vector::length(&factory.split_recipients);
        while (i < len) {
            let recipient = *vector::borrow(&factory.split_recipients, i);
            let bps = *vector::borrow(&factory.split_bps, i);
            let amount = (total * bps) / 10000;
            let part = coin::split(&mut remaining, amount, ctx);
            transfer::public_transfer(part, recipient);
            i = i + 1;
        };
        transfer::public_transfer(remaining, factory.admin_receiver);
    }

    fun assert_owner(factory: &MasterFactory, ctx: &TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == factory.owner || sender == factory.admin_receiver || is_admin_delegate(factory, sender), E_NOT_OWNER);
    }

    fun assert_super_owner(factory: &MasterFactory, ctx: &TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == factory.owner || sender == factory.admin_receiver, E_NOT_SUPER_OWNER);
    }

    fun is_admin_delegate(factory: &MasterFactory, addr: address): bool {
        if (!dynamic_field::exists_<AdminDelegatesKey>(&factory.id, AdminDelegatesKey {})) {
            return false
        };
        let delegates = dynamic_field::borrow<AdminDelegatesKey, vector<AdminDelegate>>(&factory.id, AdminDelegatesKey {});
        let len = vector::length(delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(delegates, i);
            if (d.addr == addr && d.enabled) {
                return true
            };
            i = i + 1;
        };
        false
    }

    fun find_admin_delegate_index(delegates: &vector<AdminDelegate>, addr: address): option::Option<u64> {
        let len = vector::length(delegates);
        let i = 0;
        while (i < len) {
            if (vector::borrow(delegates, i).addr == addr) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun is_frozen(factory: &MasterFactory, user: address): bool {
        let idx_opt = find_user_index(&factory.frozen_users, user);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            vector::borrow(&factory.frozen_users, idx).frozen
        } else {
            false
        }
    }

    fun find_user_index(entries: &vector<UserFreeze>, user: address): option::Option<u64> {
        let len = vector::length(entries);
        let i = 0;
        while (i < len) {
            if (vector::borrow(entries, i).user == user) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun find_company_index(factory: &MasterFactory, company_id: ID): option::Option<u64> {
        let len = vector::length(&factory.companies);
        let i = 0;
        while (i < len) {
            if (vector::borrow(&factory.companies, i).company_id == company_id) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun find_subscriber_company_index(entries: &vector<SubscriberCompany>, subscriber: address): option::Option<u64> {
        let len = vector::length(entries);
        let i = 0;
        while (i < len) {
            if (vector::borrow(entries, i).subscriber == subscriber) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun get_token_config(factory: &MasterFactory, type_name_bytes: vector<u8>): TokenConfig {
        let len = vector::length(&factory.token_configs);
        let i = 0;
        while (i < len) {
            let cfg = vector::borrow(&factory.token_configs, i);
            if (bytes_equal(&cfg.type_name, &type_name_bytes)) {
                return TokenConfig {
                    type_name: clone_bytes(&cfg.type_name),
                    accepted: cfg.accepted,
                    pegged: cfg.pegged,
                    usd_price: cfg.usd_price,
                    decimals: cfg.decimals,
                }
            };
            i = i + 1;
        };
        TokenConfig { type_name: type_name_bytes, accepted: false, pegged: false, usd_price: 0, decimals: 0 }
    }

    fun get_or_create_token_config_mut(factory: &mut MasterFactory, type_name_bytes: vector<u8>): &mut TokenConfig {
        let idx_opt = find_token_config_index(&factory.token_configs, &type_name_bytes);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            vector::borrow_mut(&mut factory.token_configs, idx)
        } else {
            vector::push_back(&mut factory.token_configs, TokenConfig { type_name: type_name_bytes, accepted: false, pegged: false, usd_price: 0, decimals: 0 });
            let idx = vector::length(&factory.token_configs) - 1;
            vector::borrow_mut(&mut factory.token_configs, idx)
        }
    }

    fun find_token_config_index(entries: &vector<TokenConfig>, type_name_bytes: &vector<u8>): option::Option<u64> {
        let len = vector::length(entries);
        let i = 0;
        while (i < len) {
            let cfg = vector::borrow(entries, i);
            if (bytes_equal(&cfg.type_name, type_name_bytes)) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun bytes_equal(a: &vector<u8>, b: &vector<u8>): bool {
        let la = vector::length(a);
        if (la != vector::length(b)) {
            return false
        };
        let i = 0;
        while (i < la) {
            if (*vector::borrow(a, i) != *vector::borrow(b, i)) {
                return false
            };
            i = i + 1;
        };
        true
    }

    fun clone_bytes(bytes: &vector<u8>): vector<u8> {
        let out = vector::empty();
        let len = vector::length(bytes);
        let i = 0;
        while (i < len) {
            vector::push_back(&mut out, *vector::borrow(bytes, i));
            i = i + 1;
        };
        out
    }

    fun clone_string(value: &string::String): string::String {
        string::utf8(clone_bytes(string::as_bytes(value)))
    }

    fun clone_plans(plans: &vector<SubscriptionPlan>): vector<SubscriptionPlan> {
        let out = vector::empty();
        let len = vector::length(plans);
        let i = 0;
        while (i < len) {
            let p = vector::borrow(plans, i);
            vector::push_back(&mut out, SubscriptionPlan {
                name: clone_string(&p.name),
                price_in_iota: p.price_in_iota,
                duration: p.duration,
                active: p.active,
            });
            i = i + 1;
        };
        out
    }

    fun clone_company_records(records: &vector<CompanyRecord>): vector<CompanyRecord> {
        let out = vector::empty();
        let len = vector::length(records);
        let i = 0;
        while (i < len) {
            let r = vector::borrow(records, i);
            vector::push_back(&mut out, CompanyRecord {
                company_id: r.company_id,
                subscriber: r.subscriber,
                company_name: clone_string(&r.company_name),
                plan_id: r.plan_id,
                expiry: r.expiry,
            });
            i = i + 1;
        };
        out
    }

    fun type_key<T>(): vector<u8> {
        let tn = type_name::get<T>();
        let s_ascii = type_name::into_string(tn);
        let s = string::from_ascii(s_ascii);
        string::into_bytes(s)
    }

    fun pow10(decimals: u8): u64 {
        let i = 0;
        let value = 1;
        while (i < decimals) {
            value = value * 10;
            i = i + 1;
        };
        value
    }
}
