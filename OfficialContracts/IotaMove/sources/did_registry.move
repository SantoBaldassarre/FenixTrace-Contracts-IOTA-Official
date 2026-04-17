module trace_shack::did_registry {
    use iota::clock::{Self, Clock};
    use iota::event;
    use iota::object::{Self, UID};
    use iota::transfer;
    use iota::tx_context::{Self, TxContext};
    use std::string;
    use std::vector;

    const STATUS_ACTIVE: u8 = 0;
    const STATUS_SUSPENDED: u8 = 1;
    const STATUS_REVOKED: u8 = 2;

    const E_EMPTY_COMPANY_NAME: u64 = 1;
    const E_EMPTY_DOCUMENT_HASH: u64 = 2;
    const E_NOT_OWNER: u64 = 3;
    const E_INVALID_STATUS: u64 = 4;
    const E_REVOKED: u64 = 5;

    /// On-chain anchor of a company DID. The object id serves as the unique
    /// DID suffix for `did:iota:<network>:<object_id>`, so the DID is
    /// resolvable directly via the IOTA Explorer or any RPC client.
    struct DidRecord has key, store {
        id: UID,
        owner: address,
        company_name: string::String,
        document_hash: vector<u8>,
        document_cid: string::String,
        status: u8,
        created_at_ms: u64,
        updated_at_ms: u64,
    }

    struct DidRegistered has copy, drop, store {
        did_object_id: address,
        owner: address,
        company_name: string::String,
        document_hash: vector<u8>,
        document_cid: string::String,
        timestamp_ms: u64,
    }

    struct DidDocumentUpdated has copy, drop, store {
        did_object_id: address,
        actor: address,
        document_hash: vector<u8>,
        document_cid: string::String,
        timestamp_ms: u64,
    }

    struct DidStatusChanged has copy, drop, store {
        did_object_id: address,
        actor: address,
        old_status: u8,
        new_status: u8,
        timestamp_ms: u64,
    }

    /// Register a new DID for the calling wallet. Creates a shared DidRecord
    /// so the DID document can be resolved by anyone on-chain. The caller is
    /// recorded as owner and must sign any future update or status change.
    public entry fun register(
        company_name: vector<u8>,
        document_hash: vector<u8>,
        document_cid: vector<u8>,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        assert!(vector::length(&company_name) > 0, E_EMPTY_COMPANY_NAME);
        assert!(vector::length(&document_hash) > 0, E_EMPTY_DOCUMENT_HASH);

        let sender = tx_context::sender(ctx);
        let now = clock::timestamp_ms(clock);
        let id = object::new(ctx);
        let did_object_id = object::uid_to_address(&id);

        let company_name_str = string::utf8(company_name);
        let document_cid_str = string::utf8(document_cid);

        event::emit(DidRegistered {
            did_object_id,
            owner: sender,
            company_name: copy company_name_str,
            document_hash: copy document_hash,
            document_cid: copy document_cid_str,
            timestamp_ms: now,
        });

        let record = DidRecord {
            id,
            owner: sender,
            company_name: company_name_str,
            document_hash,
            document_cid: document_cid_str,
            status: STATUS_ACTIVE,
            created_at_ms: now,
            updated_at_ms: now,
        };

        transfer::share_object(record);
    }

    /// Rotate the off-chain DID Document payload. Emits DidDocumentUpdated so
    /// indexers can track versions without needing to diff object contents.
    public entry fun update_document(
        record: &mut DidRecord,
        document_hash: vector<u8>,
        document_cid: vector<u8>,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let sender = tx_context::sender(ctx);
        assert!(sender == record.owner, E_NOT_OWNER);
        assert!(record.status != STATUS_REVOKED, E_REVOKED);
        assert!(vector::length(&document_hash) > 0, E_EMPTY_DOCUMENT_HASH);

        let now = clock::timestamp_ms(clock);
        record.document_hash = document_hash;
        record.document_cid = string::utf8(document_cid);
        record.updated_at_ms = now;

        event::emit(DidDocumentUpdated {
            did_object_id: object::uid_to_address(&record.id),
            actor: sender,
            document_hash: *&record.document_hash,
            document_cid: *&record.document_cid,
            timestamp_ms: now,
        });
    }

    /// Flip the DID status between active/suspended/revoked. Revocation is
    /// final for the on-chain record; a revoked DID cannot be reactivated.
    public entry fun set_status(
        record: &mut DidRecord,
        new_status: u8,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        let sender = tx_context::sender(ctx);
        assert!(sender == record.owner, E_NOT_OWNER);
        assert!(is_valid_status(new_status), E_INVALID_STATUS);
        assert!(record.status != STATUS_REVOKED, E_REVOKED);

        let old_status = record.status;
        record.status = new_status;
        record.updated_at_ms = clock::timestamp_ms(clock);

        event::emit(DidStatusChanged {
            did_object_id: object::uid_to_address(&record.id),
            actor: sender,
            old_status,
            new_status,
            timestamp_ms: record.updated_at_ms,
        });
    }

    public fun owner(record: &DidRecord): address { record.owner }
    public fun status(record: &DidRecord): u8 { record.status }
    public fun company_name(record: &DidRecord): &string::String { &record.company_name }
    public fun document_hash(record: &DidRecord): &vector<u8> { &record.document_hash }
    public fun document_cid(record: &DidRecord): &string::String { &record.document_cid }
    public fun created_at_ms(record: &DidRecord): u64 { record.created_at_ms }
    public fun updated_at_ms(record: &DidRecord): u64 { record.updated_at_ms }

    fun is_valid_status(s: u8): bool {
        s == STATUS_ACTIVE || s == STATUS_SUSPENDED || s == STATUS_REVOKED
    }
}
