/**
 * PATTERN 2: Platform Events (publisher side)
 *
 * Publishes one Order_Sync_Event__e per Order that has just been activated.
 * The event is "Publish After Commit": it is only sent if the Order update saves.
 *
 * Publish one by hand (Execute Anonymous):
 *     OrderEventPublisher.publish(new Set<Id>{ '801...' });
 */
public with sharing class OrderEventPublisher {

    public static void publishActivated(List<Order> orders, Map<Id, Order> oldMap) {
        Set<Id> activated = new Set<Id>();
        for (Order o : orders) {
            if (o.Status == 'Activated' && oldMap.get(o.Id).Status != 'Activated') {
                activated.add(o.Id);
            }
        }
        publish(activated);
    }

    public static void publish(Set<Id> orderIds) {
        if (orderIds.isEmpty()) {
            return;
        }
        List<Order_Sync_Event__e> events = new List<Order_Sync_Event__e>();
        for (Id orderId : orderIds) {
            events.add(new Order_Sync_Event__e(Order_Id__c = orderId));
        }
        for (Database.SaveResult sr : EventBus.publish(events)) {
            if (!sr.isSuccess()) {
                System.debug(LoggingLevel.ERROR, 'Event publish failed: ' + sr.getErrors());
            }
        }
    }
}
