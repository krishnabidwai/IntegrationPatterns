/**
 * PATTERN 2: Platform Events (callout worker)
 *
 * Started by OrderSyncEventTrigger. Sends each Order to the ERP org with the
 * same ErpOrderClient that the Scheduled Batch uses.
 */
public with sharing class OrderSyncQueueable implements Queueable, Database.AllowsCallouts {

    /** One callout per order; a transaction allows 100. */
    public static final Integer CHUNK_SIZE = 50;

    private final List<Id> orderIds;

    public OrderSyncQueueable(List<Id> orderIds) {
        this.orderIds = orderIds;
    }

    /** One Queueable per 50 orders. */
    public static void enqueueInChunks(List<Id> orderIds) {
        List<Id> chunk = new List<Id>();
        for (Id orderId : orderIds) {
            chunk.add(orderId);
            if (chunk.size() == CHUNK_SIZE) {
                System.enqueueJob(new OrderSyncQueueable(chunk));
                chunk = new List<Id>();
            }
        }
        if (!chunk.isEmpty()) {
            System.enqueueJob(new OrderSyncQueueable(chunk));
        }
    }

    public class OrderSyncException extends Exception {}

    public void execute(QueueableContext ctx) {
        List<Order> orders = [
            SELECT Id, OrderNumber, EffectiveDate, Status, Account.Name
            FROM Order
            WHERE Id IN :orderIds
        ];
        if (orders.isEmpty()) {
            throw new OrderSyncException('Running user ' + UserInfo.getUserName()
                + ' cannot see any of these orders: ' + orderIds);
        }

        List<String> failures = new List<String>();
        for (Order o : orders) {
            ErpOrderClient.Result r = ErpOrderClient.sendOrder(o);
            System.debug(LoggingLevel.INFO, 'Platform Event sync ' + o.OrderNumber + ' -> ' + r.message);
            if (!r.success) {
                failures.add(o.OrderNumber + ': ' + r.message);
            }
        }

        if (!failures.isEmpty()) {
            throw new OrderSyncException('Running user ' + UserInfo.getUserName() + '. '
                + String.join(failures, ' | ').left(30000));
        }
    }
}
