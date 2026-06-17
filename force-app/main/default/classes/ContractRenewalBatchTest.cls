@isTest
private class ContractRenewalBatchTest {

    @TestSetup
    static void makeData() {
        Account acc = new Account(Name = 'Test Account Renewal');
        insert acc;

        List<Contract> contracts = new List<Contract>();
        contracts.add(buildContract(acc.Id, Date.today().addMonths(-1), 2, 'Not Started', null));
        contracts.add(buildContract(acc.Id, Date.today(), 12, 'Not Started', null));
        contracts.add(buildContract(acc.Id, Date.today().addMonths(-1), 2, 'Renewal Created', null));
        insert contracts;

        for (Contract c : contracts) {
            c.Status = 'Activated';
        }
        update contracts;
    }

    private static Contract buildContract(Id accId, Date startDate, Integer term, String renewalStatus, Id renewalOppId) {
        return new Contract(
            AccountId = accId,
            StartDate = startDate,
            ContractTerm = term,
            Status = 'Draft',
            Renewal_Status__c = renewalStatus,
            Renewal_Opportunity__c = renewalOppId
        );
    }

    @isTest
    static void testHappyPath_createsRenewalOpportunity() {
        Test.startTest();
        Database.executeBatch(new ContractRenewalBatch(), 200);
        Test.stopTest();

        List<Opportunity> opps = [SELECT Id, AccountId, StageName, CloseDate FROM Opportunity];
        System.assertEquals(1, opps.size(), 'Deveria criar exatamente 1 Opportunity');
        System.assertEquals('Prospecting', opps[0].StageName, 'Stage inicial deve ser Prospecting');

        List<Contract> renewedList = [
            SELECT Renewal_Status__c, Renewal_Opportunity__c
            FROM Contract
            WHERE Renewal_Status__c = 'Renewal Created' AND Renewal_Opportunity__c != null
            LIMIT 1
        ];
        System.assertEquals(opps[0].Id, renewedList[0].Renewal_Opportunity__c, 'O lookup deve apontar para a Opportunity criada');
    }

    @isTest
    static void testOutOfWindow_doesNotCreateOpportunity() {
        Test.startTest();
        Database.executeBatch(new ContractRenewalBatch(), 200);
        Test.stopTest();

        Integer outOfWindow = [SELECT COUNT() FROM Contract WHERE ContractTerm = 12 AND Renewal_Status__c = 'Not Started'];
        System.assertEquals(1, outOfWindow, 'Contrato fora da janela deve continuar Not Started');
    }

    @isTest
    static void testAlreadyRenewed_doesNotDuplicate() {
        Test.startTest();
        Database.executeBatch(new ContractRenewalBatch(), 200);
        Test.stopTest();

        Integer oppCount = [SELECT COUNT() FROM Opportunity];
        System.assertEquals(1, oppCount, 'Contrato ja renovado nao deve gerar Opportunity duplicada');
    }

    @isTest
    static void testBulk_handles200Contracts() {
        // O @TestSetup ja cria 1 contrato elegivel. Para caber em UM unico lote
        // (limite de 1 executeBatch por teste), criamos 199 -> total 200, batch size 200.
        Account acc = [SELECT Id FROM Account LIMIT 1];
        List<Contract> bulkContracts = new List<Contract>();
        for (Integer i = 0; i < 199; i++) {
            bulkContracts.add(buildContract(acc.Id, Date.today().addMonths(-1), 2, 'Not Started', null));
        }
        insert bulkContracts;
        for (Contract c : bulkContracts) {
            c.Status = 'Activated';
        }
        update bulkContracts;

        Test.startTest();
        Database.executeBatch(new ContractRenewalBatch(), 200);
        Test.stopTest();

        // 199 do bulk + 1 do @TestSetup = 200
        Integer oppCount = [SELECT COUNT() FROM Opportunity];
        System.assertEquals(200, oppCount, 'Deveria criar 1 Opportunity por contrato elegivel');
    }

    @isTest
    static void testScheduler_enqueuesBatch() {
        Test.startTest();
        String cronExp = '0 0 0 1 1 ? 2099';
        System.schedule('Test Renewal Job', cronExp, new ContractRenewalScheduler());
        Test.stopTest();

        Integer scheduled = [SELECT COUNT() FROM CronTrigger WHERE CronJobDetail.Name = 'Test Renewal Job'];
        System.assertEquals(1, scheduled, 'O job deveria estar agendado');
    }
}
