module trace_shack::product_red_flag_manager {
    use iota::clock;
    use iota::event;
    use iota::object::{Self, ID, UID};
    use iota::transfer;
    use iota::tx_context;
    use iota::tx_context::TxContext;
    use std::option;
    use std::string;
    use std::vector;
    use trace_shack::company_supply_chain;

    struct RedFlag has store, drop {
        company_id: ID,
        product_tx_hash: vector<u8>,
        flag_description: string::String,
        additional_cid: string::String,
        timestamp: u64,
        flagged_by: address,
        flagged_by_name: string::String,
        active: bool,
        product_info: ProductInfo,
    }

    struct ProductInfo has store, drop {
        company_id: ID,
        company_name: string::String,
        product_name: string::String,
        original_ipfs: string::String,
        product_tx_hash: vector<u8>,
        product_timestamp: u64,
        product_creator: address,
    }

    struct DelegateStatus has store, drop {
        addr: address,
        enabled: bool,
        name: string::String,
    }

    struct ProductFlags has store, drop {
        company_id: ID,
        product_tx_hash: vector<u8>,
        flag_ids: vector<u64>,
    }

    struct CompanyFlags has store, drop {
        company_id: ID,
        flag_ids: vector<u64>,
    }

    struct DelegateFlags has store, drop {
        delegate: address,
        flag_ids: vector<u64>,
    }

    struct RedFlagManager has key, store {
        id: UID,
        owner: address,
        master_factory_id: ID,
        owner_name: string::String,
        delegates: vector<DelegateStatus>,
        red_flags: vector<RedFlag>,
        product_flags: vector<ProductFlags>,
        company_flags: vector<CompanyFlags>,
        delegate_flags: vector<DelegateFlags>,
        paused: bool,
    }

    struct RedFlagCreated has copy, drop, store {
        flag_id: u64,
        company_id: ID,
        product_tx_hash: vector<u8>,
        flag_description: string::String,
        additional_cid: string::String,
        flagged_by: address,
        flagged_by_name: string::String,
    }

    struct RedFlagStatusChanged has copy, drop, store {
        flag_id: u64,
        active: bool,
        changed_by: address,
    }

    struct RedFlagDelegateSet has copy, drop, store {
        delegate: address,
        name: string::String,
        enabled: bool,
    }

    struct RedFlagManagerCreated has copy, drop, store {
        manager_id: ID,
        owner: address,
    }

    const E_NOT_OWNER: u64 = 1;
    const E_NOT_AUTHORIZED: u64 = 2;
    const E_INVALID_DELEGATE: u64 = 3;
    const E_EMPTY_VALUE: u64 = 4;
    const E_PRODUCT_NOT_FOUND: u64 = 5;
    const E_INVALID_FLAG: u64 = 6;
    const E_PAUSED: u64 = 7;

    public fun create_red_flag_manager(master_factory_id: ID, owner_name: string::String, ctx: &mut TxContext): RedFlagManager {
        let owner = tx_context::sender(ctx);
        RedFlagManager {
            id: object::new(ctx),
            owner,
            master_factory_id,
            owner_name,
            delegates: vector::empty(),
            red_flags: vector::empty(),
            product_flags: vector::empty(),
            company_flags: vector::empty(),
            delegate_flags: vector::empty(),
            paused: false,
        }
    }

    public entry fun create_shared_red_flag_manager(master_factory_id: ID, owner_name: string::String, ctx: &mut TxContext) {
        let manager = create_red_flag_manager(master_factory_id, owner_name, ctx);
        let manager_id = object::id(&manager);
        let owner = tx_context::sender(ctx);
        event::emit(RedFlagManagerCreated { manager_id, owner });
        transfer::public_share_object(manager);
    }

    public fun set_red_flag_delegate(manager: &mut RedFlagManager, delegate: address, delegate_name: string::String, enabled: bool, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == manager.owner, E_NOT_OWNER);
        assert!(delegate != @0x0, E_INVALID_DELEGATE);
        if (enabled) {
            assert!(string::length(&delegate_name) > 0, E_EMPTY_VALUE);
        };
        let idx_opt = find_delegate_index(&manager.delegates, delegate);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let d = vector::borrow_mut(&mut manager.delegates, idx);
            d.enabled = enabled;
            d.name = clone_string(&delegate_name);
        } else {
            vector::push_back(&mut manager.delegates, DelegateStatus { addr: delegate, enabled, name: clone_string(&delegate_name) });
        };
        event::emit(RedFlagDelegateSet { delegate, name: delegate_name, enabled });
    }

    public fun create_red_flag(
        manager: &mut RedFlagManager,
        company: &company_supply_chain::Company,
        product_tx_hash: vector<u8>,
        flag_description: string::String,
        additional_cid: string::String,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ): u64 {
        assert!(!manager.paused, E_PAUSED);
        let sender = tx_context::sender(ctx);
        let (_, _, _, company_owner) = company_supply_chain::get_company_info(company);
        let is_company_delegate = company_supply_chain::get_product_delegate(company, sender);
        assert!(is_owner_or_delegate(manager, sender) || sender == company_owner || is_company_delegate, E_NOT_AUTHORIZED);
        assert!(string::length(&flag_description) > 0, E_EMPTY_VALUE);
        let product_info_opt = find_product_info(company, &product_tx_hash);
        assert!(option::is_some(&product_info_opt), E_PRODUCT_NOT_FOUND);
        let product_info_opt_mut = product_info_opt;
        let product_info = option::extract(&mut product_info_opt_mut);
        let company_id = product_info.company_id;
        let flagged_by_name = if (sender == manager.owner) {
            clone_string(&manager.owner_name)
        } else {
            get_delegate_name(manager, sender)
        };
        let now = clock::timestamp_ms(clock) / 1000;
        let flag = RedFlag {
            company_id,
            product_tx_hash: clone_bytes(&product_info.product_tx_hash),
            flag_description: clone_string(&flag_description),
            additional_cid: clone_string(&additional_cid),
            timestamp: now,
            flagged_by: sender,
            flagged_by_name: clone_string(&flagged_by_name),
            active: true,
            product_info,
        };
        vector::push_back(&mut manager.red_flags, flag);
        let flag_id = vector::length(&manager.red_flags) - 1;
        add_product_flag(manager, company_id, clone_bytes(&product_tx_hash), flag_id);
        add_company_flag(manager, company_id, flag_id);
        add_delegate_flag(manager, sender, flag_id);
        event::emit(RedFlagCreated {
            flag_id,
            company_id,
            product_tx_hash,
            flag_description,
            additional_cid,
            flagged_by: sender,
            flagged_by_name,
        });
        flag_id
    }

    public fun create_red_flag_with_info(
        manager: &mut RedFlagManager,
        company: &company_supply_chain::Company,
        product_name: string::String,
        original_ipfs: string::String,
        product_tx_hash: vector<u8>,
        product_timestamp: u64,
        product_creator: address,
        flag_description: string::String,
        additional_cid: string::String,
        clock: &clock::Clock,
        ctx: &mut TxContext
    ): u64 {
        assert!(!manager.paused, E_PAUSED);
        let sender = tx_context::sender(ctx);
        let (company_name, _, _, company_owner) = company_supply_chain::get_company_info(company);
        let is_company_delegate = company_supply_chain::get_product_delegate(company, sender);
        assert!(is_owner_or_delegate(manager, sender) || sender == company_owner || is_company_delegate, E_NOT_AUTHORIZED);
        assert!(string::length(&flag_description) > 0, E_EMPTY_VALUE);
        assert!(string::length(&company_name) > 0, E_EMPTY_VALUE);
        assert!(string::length(&product_name) > 0, E_EMPTY_VALUE);
        assert!(vector::length(&product_tx_hash) > 0, E_EMPTY_VALUE);
        let flagged_by_name = if (sender == manager.owner) {
            clone_string(&manager.owner_name)
        } else {
            get_delegate_name(manager, sender)
        };
        let company_id = object::id(company);
        let now = clock::timestamp_ms(clock) / 1000;
        let info = ProductInfo {
            company_id,
            company_name: clone_string(&company_name),
            product_name: clone_string(&product_name),
            original_ipfs: clone_string(&original_ipfs),
            product_tx_hash: clone_bytes(&product_tx_hash),
            product_timestamp,
            product_creator,
        };
        let flag = RedFlag {
            company_id,
            product_tx_hash: clone_bytes(&product_tx_hash),
            flag_description: clone_string(&flag_description),
            additional_cid: clone_string(&additional_cid),
            timestamp: now,
            flagged_by: sender,
            flagged_by_name: clone_string(&flagged_by_name),
            active: true,
            product_info: info,
        };
        vector::push_back(&mut manager.red_flags, flag);
        let flag_id = vector::length(&manager.red_flags) - 1;
        add_product_flag(manager, company_id, clone_bytes(&product_tx_hash), flag_id);
        add_company_flag(manager, company_id, flag_id);
        add_delegate_flag(manager, sender, flag_id);
        event::emit(RedFlagCreated {
            flag_id,
            company_id,
            product_tx_hash,
            flag_description,
            additional_cid,
            flagged_by: sender,
            flagged_by_name,
        });
        flag_id
    }

    public fun set_red_flag_status(manager: &mut RedFlagManager, flag_id: u64, active: bool, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(flag_id < vector::length(&manager.red_flags), E_INVALID_FLAG);
        assert!(is_owner_or_delegate(manager, sender), E_NOT_AUTHORIZED);
        let flag = vector::borrow_mut(&mut manager.red_flags, flag_id);
        flag.active = active;
        event::emit(RedFlagStatusChanged { flag_id, active, changed_by: sender });
    }

    public fun get_all_red_flags(manager: &RedFlagManager): vector<RedFlag> {
        clone_red_flags(&manager.red_flags)
    }

    public fun get_red_flag(manager: &RedFlagManager, flag_id: u64): RedFlag {
        clone_red_flag(vector::borrow(&manager.red_flags, flag_id))
    }

    public fun total_red_flags(manager: &RedFlagManager): u64 {
        vector::length(&manager.red_flags)
    }

    public fun get_product_red_flags(manager: &RedFlagManager, company_id: ID, product_tx_hash: vector<u8>): vector<RedFlag> {
        let ids = get_product_flag_ids(manager, company_id, &product_tx_hash);
        collect_flags(manager, ids)
    }

    public fun get_company_red_flags(manager: &RedFlagManager, company_id: ID): vector<RedFlag> {
        let ids = get_company_flag_ids(manager, company_id);
        collect_flags(manager, ids)
    }

    public fun get_delegate_red_flags(manager: &RedFlagManager, delegate: address): vector<RedFlag> {
        let ids = get_delegate_flag_ids(manager, delegate);
        collect_flags(manager, ids)
    }

    public fun get_all_delegates(manager: &RedFlagManager): (vector<address>, vector<string::String>) {
        let addresses = vector::empty();
        let names = vector::empty();
        let len = vector::length(&manager.delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(&manager.delegates, i);
            if (d.enabled) {
                vector::push_back(&mut addresses, d.addr);
                vector::push_back(&mut names, clone_string(&d.name));
            };
            i = i + 1;
        };
        (addresses, names)
    }

    public fun set_owner_name(manager: &mut RedFlagManager, new_owner_name: string::String, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == manager.owner, E_NOT_OWNER);
        assert!(string::length(&new_owner_name) > 0, E_EMPTY_VALUE);
        manager.owner_name = new_owner_name;
    }

    public fun pause(manager: &mut RedFlagManager, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == manager.owner, E_NOT_OWNER);
        manager.paused = true;
    }

    public fun unpause(manager: &mut RedFlagManager, ctx: &mut TxContext) {
        let sender = tx_context::sender(ctx);
        assert!(sender == manager.owner, E_NOT_OWNER);
        manager.paused = false;
    }

    fun is_owner_or_delegate(manager: &RedFlagManager, addr: address): bool {
        if (addr == manager.owner) {
            true
        } else {
            is_delegate(manager, addr)
        }
    }

    fun is_delegate(manager: &RedFlagManager, addr: address): bool {
        let len = vector::length(&manager.delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(&manager.delegates, i);
            if (d.addr == addr && d.enabled) {
                return true
            };
            i = i + 1;
        };
        false
    }

    fun get_delegate_name(manager: &RedFlagManager, addr: address): string::String {
        let len = vector::length(&manager.delegates);
        let i = 0;
        while (i < len) {
            let d = vector::borrow(&manager.delegates, i);
            if (d.addr == addr) {
                return clone_string(&d.name)
            };
            i = i + 1;
        };
        string::utf8(b"")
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

    fun find_product_info(company: &company_supply_chain::Company, product_tx_hash: &vector<u8>): option::Option<ProductInfo> {
        let (names, ipfs_hashes, timestamps, creators, tx_hashes) = company_supply_chain::get_products(company);
        let len = vector::length(&tx_hashes);
        let i = 0;
        while (i < len) {
            let txh = vector::borrow(&tx_hashes, i);
            if (bytes_equal(txh, product_tx_hash)) {
                let (company_name, _, _, _) = company_supply_chain::get_company_info(company);
                let info = ProductInfo {
                    company_id: object::id(company),
                    company_name,
                    product_name: clone_string(vector::borrow(&names, i)),
                    original_ipfs: clone_string(vector::borrow(&ipfs_hashes, i)),
                    product_tx_hash: clone_bytes(txh),
                    product_timestamp: *vector::borrow(&timestamps, i),
                    product_creator: *vector::borrow(&creators, i),
                };
                return option::some(info)
            };
            i = i + 1;
        };
        option::none()
    }

    fun add_product_flag(manager: &mut RedFlagManager, company_id: ID, product_tx_hash: vector<u8>, flag_id: u64) {
        let idx_opt = find_product_flag_index(&manager.product_flags, company_id, &product_tx_hash);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let entry = vector::borrow_mut(&mut manager.product_flags, idx);
            vector::push_back(&mut entry.flag_ids, flag_id);
        } else {
            let ids = vector::empty();
            vector::push_back(&mut ids, flag_id);
            vector::push_back(&mut manager.product_flags, ProductFlags { company_id, product_tx_hash, flag_ids: ids });
        };
    }

    fun add_company_flag(manager: &mut RedFlagManager, company_id: ID, flag_id: u64) {
        let idx_opt = find_company_flag_index(&manager.company_flags, company_id);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let entry = vector::borrow_mut(&mut manager.company_flags, idx);
            vector::push_back(&mut entry.flag_ids, flag_id);
        } else {
            let ids = vector::empty();
            vector::push_back(&mut ids, flag_id);
            vector::push_back(&mut manager.company_flags, CompanyFlags { company_id, flag_ids: ids });
        };
    }

    fun add_delegate_flag(manager: &mut RedFlagManager, delegate: address, flag_id: u64) {
        let idx_opt = find_delegate_flag_index(&manager.delegate_flags, delegate);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            let entry = vector::borrow_mut(&mut manager.delegate_flags, idx);
            vector::push_back(&mut entry.flag_ids, flag_id);
        } else {
            let ids = vector::empty();
            vector::push_back(&mut ids, flag_id);
            vector::push_back(&mut manager.delegate_flags, DelegateFlags { delegate, flag_ids: ids });
        };
    }

    fun get_product_flag_ids(manager: &RedFlagManager, company_id: ID, product_tx_hash: &vector<u8>): vector<u64> {
        let idx_opt = find_product_flag_index(&manager.product_flags, company_id, product_tx_hash);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            clone_u64_vector(&vector::borrow(&manager.product_flags, idx).flag_ids)
        } else {
            vector::empty()
        }
    }

    fun get_company_flag_ids(manager: &RedFlagManager, company_id: ID): vector<u64> {
        let idx_opt = find_company_flag_index(&manager.company_flags, company_id);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            clone_u64_vector(&vector::borrow(&manager.company_flags, idx).flag_ids)
        } else {
            vector::empty()
        }
    }

    fun get_delegate_flag_ids(manager: &RedFlagManager, delegate: address): vector<u64> {
        let idx_opt = find_delegate_flag_index(&manager.delegate_flags, delegate);
        if (option::is_some(&idx_opt)) {
            let idx_opt_mut = idx_opt;
            let idx = option::extract(&mut idx_opt_mut);
            clone_u64_vector(&vector::borrow(&manager.delegate_flags, idx).flag_ids)
        } else {
            vector::empty()
        }
    }

    fun collect_flags(manager: &RedFlagManager, ids: vector<u64>): vector<RedFlag> {
        let flags = vector::empty();
        let len = vector::length(&ids);
        let i = 0;
        while (i < len) {
            let id = *vector::borrow(&ids, i);
            vector::push_back(&mut flags, clone_red_flag(vector::borrow(&manager.red_flags, id)));
            i = i + 1;
        };
        flags
    }

    fun find_product_flag_index(entries: &vector<ProductFlags>, company_id: ID, product_tx_hash: &vector<u8>): option::Option<u64> {
        let len = vector::length(entries);
        let i = 0;
        while (i < len) {
            let entry = vector::borrow(entries, i);
            if (entry.company_id == company_id && bytes_equal(&entry.product_tx_hash, product_tx_hash)) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun find_company_flag_index(entries: &vector<CompanyFlags>, company_id: ID): option::Option<u64> {
        let len = vector::length(entries);
        let i = 0;
        while (i < len) {
            if (vector::borrow(entries, i).company_id == company_id) {
                return option::some(i)
            };
            i = i + 1;
        };
        option::none()
    }

    fun find_delegate_flag_index(entries: &vector<DelegateFlags>, delegate: address): option::Option<u64> {
        let len = vector::length(entries);
        let i = 0;
        while (i < len) {
            if (vector::borrow(entries, i).delegate == delegate) {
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

    fun clone_red_flag(flag: &RedFlag): RedFlag {
        RedFlag {
            company_id: flag.company_id,
            product_tx_hash: clone_bytes(&flag.product_tx_hash),
            flag_description: clone_string(&flag.flag_description),
            additional_cid: clone_string(&flag.additional_cid),
            timestamp: flag.timestamp,
            flagged_by: flag.flagged_by,
            flagged_by_name: clone_string(&flag.flagged_by_name),
            active: flag.active,
            product_info: clone_product_info(&flag.product_info),
        }
    }

    fun clone_red_flags(flags: &vector<RedFlag>): vector<RedFlag> {
        let out = vector::empty<RedFlag>();
        let len = vector::length(flags);
        let i = 0;
        while (i < len) {
            vector::push_back(&mut out, clone_red_flag(vector::borrow(flags, i)));
            i = i + 1;
        };
        out
    }

    fun clone_product_info(info: &ProductInfo): ProductInfo {
        ProductInfo {
            company_id: info.company_id,
            company_name: clone_string(&info.company_name),
            product_name: clone_string(&info.product_name),
            original_ipfs: clone_string(&info.original_ipfs),
            product_tx_hash: clone_bytes(&info.product_tx_hash),
            product_timestamp: info.product_timestamp,
            product_creator: info.product_creator,
        }
    }

    fun clone_u64_vector(values: &vector<u64>): vector<u64> {
        let out = vector::empty<u64>();
        let len = vector::length(values);
        let i = 0;
        while (i < len) {
            vector::push_back(&mut out, *vector::borrow(values, i));
            i = i + 1;
        };
        out
    }
}
