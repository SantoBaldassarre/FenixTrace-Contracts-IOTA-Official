module trace_shack::company_supply_chain {
    friend trace_shack::master_factory;
    use iota::clock;
    use iota::event;
    use iota::hash;
    use iota::object::{Self, ID, UID};
    use iota::tx_context;
    use iota::tx_context::TxContext;
    use std::bcs;
    use std::option;
    use std::string;
    use std::vector;

    struct Product has store, drop {
        name: string::String,
        ipfs_hash: string::String,
        timestamp: u64,
        added_by: address,
        tx_hash: vector<u8>,
    }

    struct DelegateStatus has store, drop {
        addr: address,
        enabled: bool,
        name: string::String,
    }

    struct DelegateProducts has store, drop {
        addr: address,
        product_ids: vector<u64>,
    }

    struct Company has key, store {
        id: UID,
        factory_id: ID,
        owner: address,
        company_name: string::String,
        plan_id: u64,
        expiry: u64,
        paused: bool,
        profile_image_cid: string::String,
        products: vector<Product>,
        delegates: vector<DelegateStatus>,
        delegate_products: vector<DelegateProducts>,
    }

    struct ProductAdded has copy, drop, store {
        name: string::String,
        ipfs_hash: string::String,
        timestamp: u64,
        added_by: address,
        tx_hash: vector<u8>,
    }

    struct ProductDelegateSet has copy, drop, store {
        delegate: address,
        enabled: bool,
    }

    struct ProfileImageSet has copy, drop, store {
        owner: address,
        cid: string::String,
    }

    struct SubscriptionExtended has copy, drop, store {
        added_seconds: u64,
        new_expiry: u64,
    }

    struct SubscriptionExpirySet has copy, drop, store {
        new_expiry: u64,
    }

    struct OwnerTransferred has copy, drop, store {
        previous_owner: address,
        new_owner: address,
    }

    const E_NOT_OWNER: u64 = 1;
    const E_NOT_AUTHORIZED: u64 = 2;
    const E_SUBSCRIPTION_EXPIRED: u64 = 3;
    const E_SUBSCRIPTION_NOT_SET: u64 = 4;
    const E_ONLY_FACTORY: u64 = 5;
    const E_INVALID_DELEGATE: u64 = 6;
    const E_EMPTY_VALUE: u64 = 7;
    const E_PAUSED: u64 = 8;
    const E_INVALID_EXPIRY: u64 = 9;
    const E_INVALID_EXTRA: u64 = 10;
    const E_INVALID_OWNER: u64 = 11;

    public(friend) fun new_company(
        factory_id: ID,
        owner: address,
        plan_id: u64,
        expiry: u64,
        company_name: string::String,
        ctx: &mut TxContext
    ): Company {
        Company {
            id: object::new(ctx),
            factory_id,
            owner,
            company_name,
            plan_id,
            expiry,
            paused: false,
            profile_image_cid: string::utf8(b""),
            products: vector::empty(),
            delegates: vector::empty(),
            delegate_products: vector::empty(),
        }
    }

    public fun get_company_info(company: &Company): (string::String, u64, u64, address) {
        (clone_string(&company.company_name), company.plan_id, company.expiry, company.owner)
    }

    public fun get_company_profile_image(company: &Company): string::String {
        clone_string(&company.profile_image_cid)
    }

    public fun get_products(
        company: &Company
    ): (vector<string::String>, vector<string::String>, vector<u64>, vector<address>, vector<vector<u8>>) {
        let len = vector::length(&company.products);
        let names = vector::empty();
        let ipfs_hashes = vector::empty();
        let timestamps = vector::empty();
        let creators = vector::empty();
        let tx_hashes = vector::empty();
        let i = 0;
        while (i < len) {
            let p = vector::borrow(&company.products, i);
            vector::push_back(&mut names, clone_string(&p.name));
            vector::push_back(&mut ipfs_hashes, clone_string(&p.ipfs_hash));
            vector::push_back(&mut timestamps, p.timestamp);
            vector::push_back(&mut creators, p.added_by);
            vector::push_back(&mut tx_hashes, clone_bytes(&p.tx_hash));
            i = i + 1;
        };
        (names, ipfs_hashes, timestamps, creators, tx_hashes)
    }

    public fun total_products(company: &Company): u64 {
        vector::length(&company.products)
    }

    public fun get_product_delegate(company: &Company, addr: address): bool {
        is_delegate(company, addr)
    }

    public fun get_product_ids_by_delegate(company: &Company, delegate: address): vector<u64> {
        let idx_opt = find_delegate_products_index(&company.delegate_products, delegate);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let entry = vector::borrow(&company.delegate_products, idx);
            clone_u64_vector(&entry.product_ids)
        } else {
            vector::empty()
        }
    }

    public fun get_all_delegate_addresses(company: &Company): (vector<address>, vector<bool>) {
        let delegates = vector::empty();
        let enabled = vector::empty();
        let len = vector::length(&company.delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(&company.delegates, i);
            vector::push_back(&mut delegates, d.addr);
            vector::push_back(&mut enabled, d.enabled);
            i = i + 1;
        };
        (delegates, enabled)
    }

    public fun get_all_delegate_info(company: &Company): (vector<address>, vector<bool>, vector<string::String>) {
        let delegates = vector::empty();
        let enabled = vector::empty();
        let names = vector::empty();
        let len = vector::length(&company.delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(&company.delegates, i);
            vector::push_back(&mut delegates, d.addr);
            vector::push_back(&mut enabled, d.enabled);
            vector::push_back(&mut names, clone_string(&d.name));
            i = i + 1;
        };
        (delegates, enabled, names)
    }

    public fun set_product_delegate(company: &mut Company, delegate: address, delegate_name: string::String, enabled: bool, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == company.owner, E_NOT_OWNER);
        assert!(delegate != @0x0, E_INVALID_DELEGATE);
        assert!(delegate != company.owner, E_INVALID_DELEGATE);
        if (enabled) {
            assert!(string::length(&delegate_name) > 0, E_EMPTY_VALUE);
        };
        let idx_opt = find_delegate_index(&company.delegates, delegate);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let d = vector::borrow_mut(&mut company.delegates, idx);
            d.enabled = enabled;
            if (string::length(&delegate_name) > 0) {
                d.name = clone_string(&delegate_name);
            };
        } else {
            vector::push_back(&mut company.delegates, DelegateStatus { addr: delegate, enabled, name: clone_string(&delegate_name) });
        };
        event::emit(ProductDelegateSet { delegate, enabled });
    }

    public fun transfer_owner(company: &mut Company, new_owner: address, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == company.owner, E_NOT_OWNER);
        assert!(new_owner != @0x0, E_INVALID_OWNER);
        assert!(new_owner != company.owner, E_INVALID_OWNER);
        let previous_owner = company.owner;
        company.owner = new_owner;
        event::emit(OwnerTransferred { previous_owner, new_owner });
    }

    public fun set_profile_image(company: &mut Company, cid: string::String, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == company.owner, E_NOT_OWNER);
        assert!(string::length(&cid) > 0, E_EMPTY_VALUE);
        company.profile_image_cid = clone_string(&cid);
        event::emit(ProfileImageSet { owner: sender, cid });
    }

    public fun clear_profile_image(company: &mut Company, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == company.owner, E_NOT_OWNER);
        company.profile_image_cid = string::utf8(b"");
        event::emit(ProfileImageSet { owner: sender, cid: string::utf8(b"") });
    }

    public fun add_product(
        company: &mut Company,
        name: string::String,
        ipfs_hash: string::String,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ) {
        assert!(!company.paused, E_PAUSED);
        let sender = tx_context::sender(ctx);
        assert!(is_owner_or_delegate(company, sender), E_NOT_AUTHORIZED);
        assert!(company.expiry > 0, E_SUBSCRIPTION_NOT_SET);
        let now = clock::timestamp_ms(clock) / 1000;
        assert!(now <= company.expiry, E_SUBSCRIPTION_EXPIRED);
        assert!(string::length(&name) > 0, E_EMPTY_VALUE);
        assert!(string::length(&ipfs_hash) > 0, E_EMPTY_VALUE);
        let data = string::into_bytes(clone_string(&name));
        vector::append(&mut data, string::into_bytes(clone_string(&ipfs_hash)));
        vector::append(&mut data, bcs::to_bytes(&now));
        vector::append(&mut data, bcs::to_bytes(&sender));
        let tx_hash = hash::keccak256(&data);
        let product = Product {
            name,
            ipfs_hash,
            timestamp: now,
            added_by: sender,
            tx_hash: clone_bytes(&tx_hash),
        };
        vector::push_back(&mut company.products, product);
        let product_id = vector::length(&company.products) - 1;
        push_delegate_product(company, sender, product_id);
        event::emit(ProductAdded {
            name: clone_string(&vector::borrow(&company.products, product_id).name),
            ipfs_hash: clone_string(&vector::borrow(&company.products, product_id).ipfs_hash),
            timestamp: now,
            added_by: sender,
            tx_hash,
        });
    }

    public(friend) fun extend_subscription(company: &mut Company, factory_id: ID, extra_time: u64) {
        assert!(extra_time > 0, E_INVALID_EXTRA);
        assert!(factory_id == company.factory_id, E_ONLY_FACTORY);
        company.expiry = company.expiry + extra_time;
        event::emit(SubscriptionExtended { added_seconds: extra_time, new_expiry: company.expiry });
    }

    public(friend) fun set_expiry_date(company: &mut Company, factory_id: ID, new_expiry: u64, clock: &clock::Clock) {
        assert!(factory_id == company.factory_id, E_ONLY_FACTORY);
        let now = clock::timestamp_ms(clock) / 1000;
        assert!(new_expiry > now, E_INVALID_EXPIRY);
        company.expiry = new_expiry;
        event::emit(SubscriptionExpirySet { new_expiry });
    }

    public(friend) fun set_initial_delegate(company: &mut Company, delegate: address) {
        let idx_opt = find_delegate_index(&company.delegates, delegate);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let d = vector::borrow_mut(&mut company.delegates, idx);
            d.enabled = true;
        } else {
            vector::push_back(&mut company.delegates, DelegateStatus { addr: delegate, enabled: true, name: string::utf8(b"") });
        };
    }

    public fun pause(company: &mut Company, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == company.owner, E_NOT_OWNER);
        company.paused = true;
    }

    public fun unpause(company: &mut Company, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == company.owner, E_NOT_OWNER);
        company.paused = false;
    }

    fun is_owner_or_delegate(company: &Company, addr: address): bool {
        if (addr == company.owner) {
            true
        } else {
            is_delegate(company, addr)
        }
    }

    fun is_delegate(company: &Company, addr: address): bool {
        let len = vector::length(&company.delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(&company.delegates, i);
            if (d.addr == addr && d.enabled) {
                return true
            };
            i = i + 1;
        };
        false
    }

    fun find_delegate_index(delegates: &vector<DelegateStatus>, addr: address): option::Option<u64> {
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

    fun find_delegate_products_index(entries: &vector<DelegateProducts>, addr: address): option::Option<u64> {
        let len = vector::length(entries);
        let i = 0;
        while (i < len) {
            if (vector::borrow(entries, i).addr == addr) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun push_delegate_product(company: &mut Company, delegate: address, product_id: u64) {
        let idx_opt = find_delegate_products_index(&company.delegate_products, delegate);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let entry = vector::borrow_mut(&mut company.delegate_products, idx);
            vector::push_back(&mut entry.product_ids, product_id);
        } else {
            let ids = vector::empty();
            vector::push_back(&mut ids, product_id);
            vector::push_back(&mut company.delegate_products, DelegateProducts { addr: delegate, product_ids: ids });
        };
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

    fun clone_u64_vector(values: &vector<u64>): vector<u64> {
        let out = vector::empty();
        let len = vector::length(values);
        let i = 0;
        while (i < len) {
            vector::push_back(&mut out, *vector::borrow(values, i));
            i = i + 1;
        };
        out
    }
}
