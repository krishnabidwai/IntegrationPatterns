/**
 * PATTERN 1: Scheduled Batch
 *
 * Picks up every Order changed since the last successful run and sends each one
 * to the ERP org. Run it now:
 *     Database.executeBatch(new OrderSyncBatch(), 50);
 * or on a schedule with OrderSyncScheduler.
 *
 * Scope must stay at or below 100: one callout per order, 100 callouts per execute.
 */
public with sharing class OrderSyncBatch
        implements Database.Batchable<SObject>, Database.AllowsCallouts, Database.Stateful {

    private final Datetime since;
    private Integer sent = 0;
    private Integer failed = 0;

    public OrderSyncBatch() {
        this(lastRunTime());
    }

    public OrderSyncBatch(Datetime since) {
        this.since = since;
    }

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, OrderNumber, EffectiveDate, Status, Account.Name
            FROM Order
            WHERE LastModifiedDate >= :since
            ORDER BY LastModifiedDate
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Order> orders) {
        for (Order o : orders) {
            ErpOrderClient.Result r = ErpOrderClient.sendOrder(o);
            if (r.success) {
                sent++;
            } else {
                failed++;
            }
            System.debug(LoggingLevel.INFO, o.OrderNumber + ' -> ' + r.message);
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug(LoggingLevel.INFO,
            'OrderSyncBatch done. Since ' + since + ': sent ' + sent + ', failed ' + failed);
    }

    /** When the previous run of this batch finished; 24 hours ago if it never ran. */
    private static Datetime lastRunTime() {
        List<AsyncApexJob> jobs = [
            SELECT CreatedDate
            FROM AsyncApexJob
            WHERE JobType = 'BatchApex'
              AND ApexClass.Name = 'OrderSyncBatch'
              AND Status = 'Completed'
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        return jobs.isEmpty() ? System.now().addHours(-24) : jobs[0].CreatedDate;
    }
}
