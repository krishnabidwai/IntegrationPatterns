/**
 * PATTERN 2: Platform Events (publisher side)
 * When an Order becomes Activated, publish an Order_Sync_Event__e.
 */
trigger OrderTrigger on Order (after update) {
    OrderEventPublisher.publishActivated(Trigger.new, Trigger.oldMap);
}
