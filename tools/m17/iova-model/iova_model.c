#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <stdbool.h>
#include <linux/kernel.h>
#include <linux/rbtree.h>
#define IOVA_ANCHOR ~0UL
struct iova{struct rb_node node;unsigned long pfn_hi,pfn_lo;};
struct iova_domain{int iova_rbtree_lock;struct rb_root rbroot;struct rb_node*cached_node,*cached32_node;unsigned long granule,start_pfn,dma_32bit_pfn,max32_alloc_size;struct iova anchor;};
#define to_iova(n) rb_entry(n,struct iova,node)
#undef min
#define min(a,b) ((a)<(b)?(a):(b))
#undef max
#define max(a,b) ((a)>(b)?(a):(b))
#define spin_lock_irqsave(l,f) ((void)(f=0))
#define spin_unlock_irqrestore(l,f) ((void)f)
#define trace_android_rvh_iommu_limit_align_shift(a,b,c) do{}while(0)
#undef WARN_ON
#define WARN_ON(x) ({if(x)printf("WARN\n");(x);})
static unsigned long fls_long(unsigned long x){return x?64-__builtin_clzl(x):0;}
static struct iova*alloc_iova_mem(void){return calloc(1,sizeof(struct iova));}
#define free_iova_mem free
#include <limits.h>
#define iova_shift(d) 12
#include "extracted.h"
#include "reserve.h"
static void init(struct iova_domain*d){memset(d,0,sizeof*d);d->start_pfn=1;d->dma_32bit_pfn=1UL<<20;d->max32_alloc_size=d->dma_32bit_pfn;d->cached_node=d->cached32_node=&d->anchor.node;d->anchor.pfn_lo=d->anchor.pfn_hi=IOVA_ANCHOR;rb_link_node(&d->anchor.node,NULL,&d->rbroot.rb_node);rb_insert_color(&d->anchor.node,&d->rbroot);}
static struct iova*al(struct iova_domain*d,unsigned long bytes,unsigned long lim){struct iova*n=alloc_iova_mem();if(__alloc_and_insert_iova_range(d,(bytes+4095)>>12,(lim>>12)+1,n,true)){free(n);return NULL;}return n;}
static void fr(struct iova_domain*d,struct iova*i){__cached_rbnode_delete_update(d,i);rb_erase(&i->node,&d->rbroot);free(i);}
static int bad(unsigned long base,struct iova*i){return ((i->pfn_hi+1)<<12)-base+511-0>0xC0000000UL+511 || (i->pfn_lo<<12)<base;}
int main(void){for(int mode=0;mode<3;mode++){struct iova_domain d;init(&d);
 if(mode==2)reserve_iova(&d,0,(0x7f800000UL-1)>>12);
 struct iova*fw=al(&d,8<<20,mode?0x7fffffff:0xffffffff);unsigned long base=fw->pfn_lo<<12;
 struct iova*c=al(&d,1<<20,0xffffffff);
 printf("%s: firmware %#lx, first 1 MB buffer %#lx%s\n",(char*[]){"rwb","rwc","rwd (reserved below)"}[mode],base,c->pfn_lo<<12,bad(base,c)?"  <- error 55":"  ok");
 fr(&d,c);struct iova*p[256]={0};int n=0,b=0,f=0;srand(1);
 for(int i=0;i<300000;i++){int k=rand()%256;if(p[k]){fr(&d,p[k]);p[k]=0;}else{unsigned long s=(rand()%8==0)?7UL<<20:(1+rand()%800)*4096UL;p[k]=al(&d,s,0xffffffff);n++;if(!p[k])f++;else b+=bad(base,p[k]);}}
 printf("   random use: %d allocations, %d out of reach, %d failed\n",n,b,f);}
 return 0;}
