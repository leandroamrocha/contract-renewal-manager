public class ContractRenewalScheduler implements Schedulable {
    public void execute(SchedulableContext sc) {
        // Batch size 200: balanceia governor limits e número de execuções
        Database.executeBatch(new ContractRenewalBatch(), 200);
    }
}