module trace_shack::notarization {
    use iota::clock::{Self, Clock};
    use iota::event;
    use iota::tx_context::{Self, TxContext};
    use std::vector;

    const E_EMPTY_ENTITY_REFERENCE: u64 = 1;
    const E_EMPTY_CONTENT_HASH: u64 = 2;
    const E_INVALID_ENTITY_TYPE: u64 = 3;

    // Entity type enumeration (keep in sync with the TypeScript mapping
    // in lib/notarization/client.ts).
    //   0 = label
    //   1 = red_flag
    //   2 = did
    //   3 = red_flag_status_update
    const ENTITY_TYPE_LABEL: u8 = 0;
    const ENTITY_TYPE_RED_FLAG: u8 = 1;
    const ENTITY_TYPE_DID: u8 = 2;
    const ENTITY_TYPE_RED_FLAG_STATUS_UPDATE: u8 = 3;

    struct NotarizationRecorded has copy, drop, store {
        actor: address,
        entity_type: u8,
        entity_reference: vector<u8>,
        source_tx_digest: vector<u8>,
        content_hash: vector<u8>,
        timestamp_ms: u64,
    }

    public entry fun record(
        entity_type: u8,
        entity_reference: vector<u8>,
        source_tx_digest: vector<u8>,
        content_hash: vector<u8>,
        clock: &Clock,
        ctx: &mut TxContext,
    ) {
        assert!(is_valid_entity_type(entity_type), E_INVALID_ENTITY_TYPE);
        assert!(vector::length(&entity_reference) > 0, E_EMPTY_ENTITY_REFERENCE);
        assert!(vector::length(&content_hash) > 0, E_EMPTY_CONTENT_HASH);

        event::emit(NotarizationRecorded {
            actor: tx_context::sender(ctx),
            entity_type,
            entity_reference,
            source_tx_digest,
            content_hash,
            timestamp_ms: clock::timestamp_ms(clock),
        });
    }

    fun is_valid_entity_type(t: u8): bool {
        t == ENTITY_TYPE_LABEL
            || t == ENTITY_TYPE_RED_FLAG
            || t == ENTITY_TYPE_DID
            || t == ENTITY_TYPE_RED_FLAG_STATUS_UPDATE
    }
}
