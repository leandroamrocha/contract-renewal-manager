public with sharing class ContractRenewalController {

    // Leitura: contratos a vencer em 90 dias, ainda nao renovados.
    // cacheable=true habilita o @wire e o cache do lado cliente.
    @AuraEnabled(cacheable=true)
    public static List<ContractWrapper> getExpiringContracts() {
        Date today = Date.today();
        Date horizon = today.addDays(90);

        List<Contract> contracts = [
            SELECT Id, ContractNumber, Account.Name, EndDate, Status,
                   Renewal_Status__c, Renewal_Opportunity__c
            FROM Contract
            WHERE Status = 'Activated'
              AND EndDate != null
              AND EndDate >= :today
              AND EndDate <= :horizon
            ORDER BY EndDate ASC
        ];

        List<ContractWrapper> result = new List<ContractWrapper>();
        for (Contract con : contracts) {
            result.add(new ContractWrapper(con, today.daysBetween(con.EndDate)));
        }
        return result;
    }

    // Acao: cria a Opportunity de renovacao para um contrato especifico.
    @AuraEnabled
    public static Id createRenewal(Id contractId) {
        Contract con = [
            SELECT Id, AccountId, Account.Name, EndDate, OwnerId,
                   ContractNumber, Renewal_Status__c, Renewal_Opportunity__c
            FROM Contract
            WHERE Id = :contractId
            LIMIT 1
        ];

        if (con.Renewal_Opportunity__c != null) {
            throw new AuraHandledException('Este contrato ja possui uma renovacao.');
        }

        Opportunity opp = new Opportunity(
            Name = 'Renovacao - ' + con.Account.Name + ' (' + con.ContractNumber + ')',
            AccountId = con.AccountId,
            StageName = 'Prospecting',
            CloseDate = con.EndDate,
            OwnerId = con.OwnerId
        );

        TriggerHandler.bypass('ContractTriggerHandler');
        insert opp;

        con.Renewal_Opportunity__c = opp.Id;
        con.Renewal_Status__c = 'Renewal Created';
        update con;
        TriggerHandler.clearBypass('ContractTriggerHandler');

        return opp.Id;
    }

    // Wrapper para enviar ao LWC dados ja formatados (dias, faixa de urgencia)
    public class ContractWrapper {
        @AuraEnabled public Id contractId;
        @AuraEnabled public String contractNumber;
        @AuraEnabled public String accountName;
        @AuraEnabled public Date endDate;
        @AuraEnabled public Integer daysUntilExpiration;
        @AuraEnabled public String renewalStatus;
        @AuraEnabled public Boolean hasRenewal;
        @AuraEnabled public String urgency;

        public ContractWrapper(Contract con, Integer days) {
            this.contractId = con.Id;
            this.contractNumber = con.ContractNumber;
            this.accountName = con.Account.Name;
            this.endDate = con.EndDate;
            this.daysUntilExpiration = days;
            this.renewalStatus = con.Renewal_Status__c;
            this.hasRenewal = con.Renewal_Opportunity__c != null;
            this.urgency = days <= 30 ? 'Critical' : (days <= 60 ? 'Warning' : 'Normal');
        }
    }
}
