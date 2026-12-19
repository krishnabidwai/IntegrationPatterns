@IsTest
private class OrderSyncBatchTest {

    /** Fakes the ERP org's Composite API. */
    private class ErpMock implements HttpCalloutMock {
        private final Boolean succeed;
        ErpMock(Boolean succeed) { this.succeed = succeed; }

        public HttpResponse respond(HttpRequest req) {
            System.assert(req.getEndpoint().startsWith('callout:ERP_Org'), 'Must use the named credential');
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody(succeed
                ? '{"compositeResponse":['
                  + '{"referenceId":"erpAccount","httpStatusCode":201,"body":{"id":"001000000000001AAA","success":true}},'
                  + '{"referenceId":"erpOrder","httpStatusCode":201,"body":{"id":"801000000000001AAA","success":true}}]}'
                : '{"compositeResponse":['
                  + '{"referenceId":"erpAccount","httpStatusCode":400,"body":[{"errorCode":"REQUIRED_FIELD_MISSING","message":"Name"}]},'
                  + '{"referenceId":"erpOrder","httpStatusCode":400,"body":[{"errorCode":"PROCESSING_HALTED","message":"halted"}]}]}');
            return res;
        }
    }

    @TestSetup
    static void setup() {
        Account a = new Account(Name = 'Acme Corp');
        insert a;
        insert new Order(AccountId = a.Id, EffectiveDate = Date.today(), Status = 'Draft');
    }

    @IsTest
    static void clientParsesSuccess() {
        Test.setMock(HttpCalloutMock.class, new ErpMock(true));
        Order o = [SELECT Id, OrderNumber, EffectiveDate, Status, Account.Name FROM Order LIMIT 1];

        Test.startTest();
        ErpOrderClient.Result r = ErpOrderClient.sendOrder(o);
        Test.stopTest();

        Assert.isTrue(r.success, r.message);
        Assert.areEqual('801000000000001AAA', r.erpOrderId);
    }

    @IsTest
    static void clientReportsFailure() {
        Test.setMock(HttpCalloutMock.class, new ErpMock(false));
        Order o = [SELECT Id, OrderNumber, EffectiveDate, Status, Account.Name FROM Order LIMIT 1];

        Test.startTest();
        ErpOrderClient.Result r = ErpOrderClient.sendOrder(o);
        Test.stopTest();

        Assert.isFalse(r.success);
        Assert.isTrue(r.message.contains('REQUIRED_FIELD_MISSING'), r.message);
    }

    @IsTest
    static void batchRuns() {
        Test.setMock(HttpCalloutMock.class, new ErpMock(true));

        Test.startTest();
        Id jobId = Database.executeBatch(new OrderSyncBatch(), 50);
        Test.stopTest();

        AsyncApexJob job = [SELECT Status, NumberOfErrors, JobItemsProcessed FROM AsyncApexJob WHERE Id = :jobId];
        Assert.areEqual('Completed', job.Status);
        Assert.areEqual(0, job.NumberOfErrors);
        Assert.areEqual(1, job.JobItemsProcessed);
    }

    @IsTest
    static void schedulerSchedulesHourly() {
        Test.setMock(HttpCalloutMock.class, new ErpMock(true));
        Test.startTest();
        Id cronId = OrderSyncScheduler.scheduleHourly();
        Test.stopTest();

        CronTrigger ct = [SELECT CronExpression FROM CronTrigger WHERE Id = :cronId];
        Assert.areEqual('0 0 * * * ?', ct.CronExpression);
    }
}
