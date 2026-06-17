public virtual class TriggerHandler {
    // Conjunto de handlers desativados (bypass) - útil em data loads e testes
    private static Set<String> bypassedHandlers = new Set<String>();

    // Roteia o contexto do trigger para o método correto
    public void run() {
        if (isBypassed(getHandlerName())) {
            return;
        }

        switch on Trigger.operationType {
            when BEFORE_INSERT { beforeInsert(); }
            when BEFORE_UPDATE { beforeUpdate(); }
            when BEFORE_DELETE { beforeDelete(); }
            when AFTER_INSERT  { afterInsert();  }
            when AFTER_UPDATE  { afterUpdate();  }
            when AFTER_DELETE  { afterDelete();  }
            when AFTER_UNDELETE { afterUndelete(); }
        }
    }

    // Métodos virtuais - cada handler concreto sobrescreve o que precisar
    protected virtual void beforeInsert()  {}
    protected virtual void beforeUpdate()  {}
    protected virtual void beforeDelete()  {}
    protected virtual void afterInsert()   {}
    protected virtual void afterUpdate()   {}
    protected virtual void afterDelete()   {}
    protected virtual void afterUndelete() {}

    // Mecanismo de bypass
    public static void bypass(String handlerName) {
        bypassedHandlers.add(handlerName);
    }
    public static void clearBypass(String handlerName) {
        bypassedHandlers.remove(handlerName);
    }
    public static Boolean isBypassed(String handlerName) {
        return bypassedHandlers.contains(handlerName);
    }

    private String getHandlerName() {
        return String.valueOf(this).split(':')[0];
    }
}