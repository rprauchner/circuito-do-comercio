-- ---------- CONFERÊNCIA: só segue se as funções instaladas forem as versões esperadas ----------
do $conf$
declare r record; v text; ruins text := '';
begin
  for r in select * from (values
    ('adm_modo','p_modo text','e4d98b951979ede3c6f97df2f2451498','b3add8855345b8f12d6425517cbd6b39',false),
    ('adm_equipe_del','p_usuario uuid','e11c4f5e737c1ac25bb9c7ba48cb32c6','697995971b82a90eec0ccf0fa742e570',false),
    ('adm_zerar_edicao','','4888a762959c41b85270eeee3f494817','189a9114006e35b851b2b6579c62b786',false),
    ('adm_nova_edicao','p_nome text, p_d1 date, p_d2 date','b576f95dd16bdafefbb535179f143d18','3000810a9571f0fa4bd7ec61bb96c9b5',false),
    ('adm_equipe_add','p_email text, p_entidade text','366ecde32283ff10a4a86a03c9697252','9b8823a32aaa53ae0ac3d08afb8bf14f',false),
    ('passaporte','p_token text','fdbcddcf223b8d4a4f9b83083f8db928','56f560f3761bcdbad8a77ea965214a78',false),
    ('pedir_carimbo','p_token text, p_codigo text','03697eaec3fea014155ae84c43ba7ef8','d1dea57a72884d09ce99d4ec5b4f0d3f',false),
    ('adm_loja_senha','p_id uuid, p_senha text','0454633373ac6c9f048f0454509c48e6','280190372591174a9d1226c725b9cc84',false),
    ('adm_vale_add','p_loja uuid, p_valor numeric, p_qtd integer','95efa9373a20600b1e4ad1f119059968','ca128f674cd30e390c35835af672d5d1',false),
    ('confirmar_leitura','p_token text, p_id bigint, p_tipo text','89f0a1b561603f0e917fe34e52f40586','b48e86c660dad132b5787ba3e11d597a',false),
    ('painel_loja','p_token text','3ebed5fcf4c0c808bb9fbfdc8889c964','aba31d3cab2d648cd9607749df083dab',false),
    ('adm_sorteio_add','p_qtd integer','320115e1d0a603fe3e3de049b4bc30d5','1ffe517d9ae5598f670d699a07d561da',false),
    ('adm_sorteio_redistribuir','','bcd4f81c99edf8ba175bf3f42063715a','9984779cfa1f7d1bf65e9ebd40e4ecf3',false),
    ('adm_carimbos','p_loja uuid, p_tipo text, p_de date, p_ate date, p_busca text','4ba57361aa7a03cfd70fa9d7feb9af1c','500257f7eff51cd8d497a02e9597a7cc',false),
    ('lojas_publicas','','6b8fae3fa897afc98cd2b367db08efae','68949e9d8d51b43fa883035a43595836',false),
    ('sortear','p_sorteio bigint','3b5335c44150ca3f7a7e97337044b800','64f39f187ea86aadd845e9b8d9d81115',false),
    ('adm_premio_aceitar','p_id bigint','d62b78b316dbefa47e007a9872000122','a89582f5d02c276e81a7617d3c07a933',false),
    ('adm_recado_enviar','p_titulo text, p_texto text, p_loja uuid, p_importante boolean','057ec9be5344de3609da00d3de615f6e','cad91fe471c25848e62758fe3b054ceb',false),
    ('adm_sorteio_salvar','p_id bigint, p_vales bigint[]','ca541ed17ed94ec195d928019907677a','9ccae0846fffb63cd01dabb696387e84',false),
    ('loja_premio_add','p_token text, p_tipo text, p_valor numeric, p_descricao text, p_qtd integer','de997401158cc6ca8d29719310f52349','022d2eee9d07dcd64b3b9c47cc6b1da3',false),
    ('adm_crm','p_busca text, p_segmento text, p_loja uuid, p_min integer','f9ee2292021863c8fb8e5b0caab586d9','34e484d690c8ea4c2d0170de4c2f377b',false),
    ('_adm_alertas_base','','fd4b595ca57fb91dcfd9c96a15aa7eac','a5a6a47eda48632bf08d3f41ee0a2275',false),
    ('adm_experiencias','','ec1282c879c7e8e3c730f67797a29efe','f48531bb7f658ad0fd84c6f263468afd',false),
    ('adm_liquida','','1007054eab1aa3895e00feabfd759cdc','50e22b690bd703e42be625d1567eca99',false),
    ('adm_teste_lista','','09056f62b11191542a42e965e45c530e','4d972b7d7447aa24a522b2133ee83a19',false),
    ('adm_teste_criar','p_lojas integer, p_clientes integer','f4d9d78a51044e94dcd80060212dfe79','7b9d982a271dea229336a67019c24dc8',false),
    ('adm_responder','p_loja uuid, p_texto text','180cdbf670186dc451996c4756dbbfea','4b9c8a939ba40cc022baec4afd701d93',false),
    ('anonimizar_vencidos','p_dias integer','bc910857ca1599e54b81d9ad8cb0317e','d18722153db7b79a0a17dc90b5c85805',false),
    ('adm_oferta_salvar','p_loja uuid, p_id bigint, p_produto text, p_segmento text, p_preco_antes numeric, p_preco numeric, p_pagamento text, p_quantidade integer, p_destaque boolean, p_relampago_inicio timestamp with time zone, p_relampago_fim timestamp with time zone, p_fotos text[], p_tipo text, p_valida_ate date, p_pix_desconto integer','8c767fcbec0bf39da5360cfa440a58fa','99bc9f0ee920958f41b2e20d3191b659',false),
    ('adm_loja_ofertas','p_loja uuid','701896ad31fc3281c4fd694817d00aa4','6e140ab6bd1e07acd386598ee7447182',false),
    ('painel_entidade','','2c5bd410d7a8a723b04b5f3fb7d016f9','28aeac57f3424030ca4614256fdf61d4',false),
    ('adm_apagar_demo','p_tudo boolean','7ec41b557e3910ba86f08f61e6a7c49d','15081e97ab7d45450912c5a9f55824e2',false),
    ('premios_resumo','','26c4706a2999625a8f38472736ebff2e','5ecdf03d8bff42d1e7b1e4fd887809cf',false),
    ('adm_recados','','902d2ab84c53a3bbfdbb450d6907f674','74c4d205b8cebea32d1befccf0b3e049',false),
    ('loja_recados','p_token text','f3f31e92850e853b8d5861b448368ec0','33f46ea1ad5de600a160c404140f084d',false),
    ('adm_datas','p_d1 date, p_d2 date, p_abre time without time zone, p_fecha time without time zone','31fcfa8298bae5265c01d2fe5de6cbed','ab99337518a92b179ace2161f5d7d2ac',false),
    ('cliente_dados','p_token text','b94ff5dd79e8a040f8d1af9a0ffdce14','893ae2df334ec044a388b1c0095111c0',false),
    ('painel_adm','','7663a6e7ca2e89c6a74142d1a11a18a6','6ec859a48d590d1508772a5d48f14242',false),
    ('loja_premio_editar','p_token text, p_id bigint, p_valor numeric, p_descricao text','082201bfcb6493de5aa37063c2bb3c98','06d552ecadcf9387953817f526431429',false),
    ('adm_reservas','','12348208fe83e20d9a208060521bccf6','5e3700511d90af56df9d35ab99dac085',false),
    ('adm_dados_pedidos','','5fa2773641e5af41c673bd6d7fbb4474','50a6b1a63c05f134fb800eb37029209e',false),
    ('adm_dados_pedido','p_loja uuid, p_aceitar boolean','d6e58d5469d71cfc888ad49153d15bb2','4441644277c09bdeeba957318601839f',false),
    ('adm_loja_senha_provisoria','p_loja uuid','83698e1f579065dea1398eb8a33fba82','a310c52b09125cf20c1302c42ae26321',false),
    ('adm_alertas','','e0d2bf53df7fa21ef8fcf2c169cec3bf','da57b5ef99cfab28d244b307862d96dc',false),
    ('adm_resultados','','7056957746043f588bcf7aa127c9fd43','4c073d29b8ca0441d9a338ebabc230a8',false),
    ('adm_senha_pedidos','','f57b7a69c8bcdebe0f2fe457376a7eef','718d052f0e7429e6b35cdbabbc9f5bfb',false),
    ('adm_entidade_senha','p_usuario uuid, p_senha text','243cfbb0d9e002085aff3f1d7e20ac06','2334c3142c29cb0d5ce5efbe2309c4b6',false),
    ('adm_contatos_autorizados','','6c57da72a942d8e98ff09f7a3e1aaf21','a92d8cefc02857824b73bd406025a92f',true),
    ('adm_vendas','','c3073d50501d414df0367ff6ed3b71c0','fb6d83aeb8d89cbf94b522d274a18560',false),
    ('adm_reservas_arquivo','','205b358d179e7876e66916d0295379db','3b084bbc8d35e97b7e0c143360de7920',false),
    ('loja_boletim','p_token text','0117b66f920d61dce46543581eee2082','558af62ed7baf1960bc96b11c13588fd',true)
  ) t(nome, args, antes, depois, pode_faltar) loop
    select md5(replace(p.prosrc, E'\r', '')) into v from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = r.nome and pg_get_function_identity_arguments(p.oid) = r.args;
    if v is null then
      if not r.pode_faltar then ruins := ruins || ' ' || r.nome || '(não existe)'; end if;
    elsif v not in (r.antes, r.depois) then ruins := ruins || ' ' || r.nome;
    end if;
  end loop;
  if ruins <> '' then
    raise exception 'NADA FOI ALTERADO. Estas funções estão diferentes do esperado:%. Avise antes de seguir.', ruins;
  end if;
end $conf$;
