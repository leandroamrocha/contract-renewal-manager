public class ContractTriggerHandler extends TriggerHandler {

    private List<Contract> newContracts;
    private Map<Id, Contract> oldContractMap;

    public ContractTriggerHandler() {
        this.newContracts = (List<Contract>) Trigger.new;
        this.oldContractMap = (Map<Id, Contract>) Trigger.oldMap;
    }

    protected override void beforeInsert() {
        // Regra: todo contrato novo começa com renovação "Not Started"
        for (Contract con : newContracts) {
            if (String.isBlank(con.Renewal_Status__c)) {
                con.Renewal_Status__c = 'Not Started';
            }
        }
    }

    // afterUpdate, etc. virão nas próximas etapas
}