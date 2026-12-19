@IsTest
private class OrderPlatformEventTest {

    private static Integer completedSyncJobs() {
        return [SELECT COUNT() FROM AsyncApexJob
                WHERE ApexClass.Name = 'OrderSyncQueueable' AND Status = 'Completed'];
    }

    /** Fakes the ERP org's Composite API. */
    private class ErpMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('{"compositeResponse":['
                + '{"referenceId":"erpAccount","httpStatusCode":201,"body":{"id":"001000000000001AAA","success":true}},'
                + '{"referenceId":"erpOrder","httpStatusCode":201,"body":{"id":"801000000000001AAA","success":true}}]}');
            return res;
        }
    }

    @TestSetup
    static void setup() {
        Account a = new Account(Name = 'Globex');
        insert a;
        Product2 p = new Product2(Name = 'Widget', ProductCode = 'W-1', IsActive = true);
        insert p;
        PricebookEntry pbe = new PricebookEntry(
            Pricebook2Id = Test.getStandardPricebookId(), Product2Id = p.Id, UnitPrice = 10, IsActive = true);
        insert pbe;
        Order o = new Order(AccountId = a.Id, EffectiveDate = Date.today(), Status = 'Draft',
                            Pricebook2Id = Test.getStandardPricebookId());
        insert o;
        insert new OrderItem(OrderId = o.Id, PricebookEntryId = pbe.Id, Quantity = 2, UnitPrice = 10);
    }

    @IsTest
    static void activatingAnOrderSendsItToErp() {
        Test.setMock(HttpCalloutMock.class, new ErpMock());
        Order o = [SELECT Id FROM Order LIMIT 1];

        Test.startTest();
        o.Status = 'Activated';
        update o;
        Test.getEventBus().deliver();
        Test.stopTest();

        Assert.areEqual(1, completedSyncJobs(), 'The order was sent to the ERP org');
    }

    @IsTest
    static void otherUpdatesDoNotPublish() {
        Test.setMock(HttpCalloutMock.class, new ErpMock());
        Order o = [SELECT Id FROM Order LIMIT 1];

        Test.startTest();
        o.Description = 'Just a note';
        update o;
        Test.getEventBus().deliver();
        Test.stopTest();

        Assert.areEqual(0, completedSyncJobs(), 'A Draft order is not sent');
    }

    @IsTest
    static void manualPublishSendsOrder() {
        Test.setMock(HttpCalloutMock.class, new ErpMock());
        Order o = [SELECT Id FROM Order LIMIT 1];

        Test.startTest();
        OrderEventPublisher.publish(new Set<Id>{ o.Id });
        Test.getEventBus().deliver();
        Test.stopTest();

        Assert.areEqual(1, completedSyncJobs());
    }

    @IsTest
    static void largeEventBatchesAreChunked() {
        List<Id> ids = new List<Id>();
        Id orderId = [SELECT Id FROM Order LIMIT 1].Id;
        for (Integer i = 0; i < 120; i++) {
            ids.add(orderId);
        }

        Test.startTest();
        OrderSyncQueueable.enqueueInChunks(ids);
        Assert.areEqual(3, Limits.getQueueableJobs(), '120 ids -> 3 jobs of up to 50');
        Test.setMock(HttpCalloutMock.class, new ErpMock());
        Test.stopTest();
    }
}
