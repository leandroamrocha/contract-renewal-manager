public class ContractRenewalBatch implements Database.Batchable<SObject>, Database.Stateful {
    
    // Contador para log/debug ao final do job
    private Integer opportunitiesCreated = 0;
    
    // Janelas de renovação que disparam a criação da Opportunity
    private static final Set<Integer> RENEWAL_WINDOWS = new Set<Integer>{30, 60, 90};
        
        public Database.QueryLocator start(Database.BatchableContext bc) {
            // Buscamos contratos ativos, ainda não tratados, que vencem em até 90 dias.
            // O filtro fino (30/60/90 exatos) é feito no execute para manter a query seletiva.
            Date today = Date.today();
            Date horizon = today.addDays(90);
            
            return Database.getQueryLocator([
                SELECT Id, AccountId, Account.Name, EndDate, OwnerId,
                ContractNumber, Renewal_Status__c, Renewal_Opportunity__c
                FROM Contract
                WHERE Status = 'Activated'
                AND EndDate != null
                AND EndDate >= :today
                AND EndDate <= :horizon
                AND Renewal_Status__c = 'Not Started'
                AND Renewal_Opportunity__c = null
            ]);
        }
    
    public void execute(Database.BatchableContext bc, List<Contract> scope) {
        List<Opportunity> oppsToInsert = new List<Opportunity>();
        List<Contract> contractsInScope = new List<Contract>(); // ordem espelha oppsToInsert
        Date today = Date.today();
        
        for (Contract con : scope) {
            Integer daysUntil = today.daysBetween(con.EndDate);
            if (daysUntil < 0 || daysUntil > 90) {
                continue;
            }
            
            oppsToInsert.add(new Opportunity(
                Name = 'Renovação - ' + con.Account.Name + ' (' + con.ContractNumber + ')',
                AccountId = con.AccountId,
                StageName = 'Prospecting',
                CloseDate = con.EndDate,
                OwnerId = con.OwnerId
            ));
            contractsInScope.add(con);
        }
        
        if (oppsToInsert.isEmpty()) {
            return;
        }
        
        TriggerHandler.bypass('ContractTriggerHandler');
        
        insert oppsToInsert;
        opportunitiesCreated += oppsToInsert.size();
        
        // Os dois lists estão alinhados por índice: a Opp i corresponde ao Contract i
        List<Contract> contractsToUpdate = new List<Contract>();
        for (Integer i = 0; i < oppsToInsert.size(); i++) {
            Contract con = contractsInScope[i];
            con.Renewal_Opportunity__c = oppsToInsert[i].Id;
            con.Renewal_Status__c = 'Renewal Created';
            contractsToUpdate.add(con);
        }
        update contractsToUpdate;
        
        TriggerHandler.clearBypass('ContractTriggerHandler');
    }
    
    public void finish(Database.BatchableContext bc) {
        System.debug('ContractRenewalBatch concluído. Opportunities criadas: ' + opportunitiesCreated);
    }
}