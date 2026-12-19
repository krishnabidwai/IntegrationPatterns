/**
 * Runs OrderSyncBatch on a schedule.
 *
 * Every hour, on the hour (Execute Anonymous):
 *     OrderSyncScheduler.scheduleHourly();
 */
public with sharing class OrderSyncScheduler implements Schedulable {

    public static final String JOB_NAME = 'CRM to ERP Order Sync';

    public void execute(SchedulableContext sc) {
        Database.executeBatch(new OrderSyncBatch(), 50);
    }

    public static Id scheduleHourly() {
        // sec min hour day-of-month month day-of-week
        return System.schedule(JOB_NAME, '0 0 * * * ?', new OrderSyncScheduler());
    }
}
