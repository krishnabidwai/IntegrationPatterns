/**
 * PATTERN 2: Platform Events (subscriber side)
 *
 * Runs asynchronously, after the publishing transaction commits.
 * Triggers cannot make callouts, so the work is handed to a Queueable.
 */
trigger OrderSyncEventTrigger on Order_Sync_Event__e (after insert) {
    List<Id> orderIds = new List<Id>();
    for (Order_Sync_Event__e e : Trigger.new) {
        orderIds.add(e.Order_Id__c);
    }
    OrderSyncQueueable.enqueueInChunks(orderIds);
}
